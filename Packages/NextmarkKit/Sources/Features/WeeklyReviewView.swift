//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import SwiftUI
import Observation
import Model
import Library
import Intelligence
import Moments
import DesignSystem

/// Where the app should go next, e.g. after a notification tap, and menu commands
/// (New Note, Find). RootView follows it.
@MainActor
@Observable
public final class AppNavigator {
    public enum Command: Sendable, Equatable {
        case newNote, newGroup, search
    }

    public var destination: MomentDestination?
    /// The window `destination` is for (a scene's persistent identifier), where there are several.
    public var destinationScene: String?
    public var command: Command?
    /// The window `command` is for (the one in front), or nil for whichever library
    /// window sees it first.
    public var commandWindow: UUID?
    /// A Pro feature to offer now (the paywall), as something saved just showed it.
    public var paywall: ProFeature?

    public init() {}

    public func offer(_ feature: ProFeature) {
        paywall = feature
    }

    public func open(_ destination: MomentDestination, scene: String? = nil) {
        destinationScene = scene
        self.destination = destination
    }

    public func perform(_ command: Command, in window: UUID? = nil) {
        commandWindow = window
        self.command = command
    }
}

/// The Weekly Review (PRD M2): a short stack of saves that are coming up, have
/// open actions, are new this week, or have gone stale. Do · Keep · Toss each one.
struct WeeklyReviewView: View {
    let services: LibraryServices
    @State private var cards: [ReviewCard] = []
    @State private var index = 0
    @State private var isLoaded = false
    @State private var tally = Tally()
    @State private var lastTossed: ReviewCard?
    @State private var drag: CGSize = .zero
    /// The arrow keys decide only while the stack has focus, never while typing elsewhere.
    @FocusState private var isStackFocused: Bool

    struct Tally {
        var done = 0
        var kept = 0
        var tossed = 0
    }

    private enum Decision {
        case doIt, keep, toss
    }

    var body: some View {
        // The card grows with the window: a full-screen Mac window gets a card to match,
        // a phone one that fits.
        GeometryReader { geometry in
            review(in: geometry.size)
        }
        .navigationTitle("Weekly Review")
        // Once: coming back from an opened card goes on where the review was.
        .task { if !isLoaded { await load() } }
    }

    /// The card's size: about half the width, room left for the controls under it.
    static func cardSize(in space: CGSize) -> CGSize {
        let width = min(max(space.width * 0.55, 320), 820, space.width - 32)
        let height = min(max(space.height - 260, 280), width * 1.1)
        return CGSize(width: max(width, 0), height: max(height, 0))
    }

    private func review(in space: CGSize) -> some View {
        VStack(spacing: 20) {
            if !isLoaded {
                ProgressView()
            } else if index < cards.count {
                Text("\(index + 1) of \(cards.count)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                stack(size: Self.cardSize(in: space))
                    .focusable()
                    .focused($isStackFocused)
                    .focusEffectDisabled()
                    .onKeyPress(.leftArrow) { decide(.toss); return .handled }
                    .onKeyPress(.rightArrow) { decide(.keep); return .handled }
                    .onKeyPress(.upArrow) { decide(.doIt); return .handled }
                    .onAppear { isStackFocused = true }
                NavigationLink(value: ItemLink(id: cards[index].id)) {
                    Label("Open", systemImage: "arrow.up.right.square")
                }
                .buttonStyle(.borderless)
                .help(Text("Open this save before you decide"))
                controls
            } else {
                finished
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func stack(size: CGSize) -> some View {
        ZStack {
            ForEach(Array((index..<min(index + 3, cards.count)).reversed()), id: \.self) { position in
                let depth = position - index
                ReviewCardView(card: cards[position], isLarge: size.width >= 560)
                    .scaleEffect(1 - CGFloat(depth) * 0.05)
                    .offset(y: CGFloat(depth) * 14)
                    .offset(depth == 0 ? drag : .zero)
                    .rotationEffect(.degrees(depth == 0 ? Double(drag.width) / 25 : 0))
                    .allowsHitTesting(depth == 0)
                    .gesture(swipe, isEnabled: depth == 0)
                    .accessibilityHidden(depth != 0)
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(.snappy, value: index)
    }

    private var swipe: some Gesture {
        DragGesture()
            .onChanged { drag = $0.translation }
            .onEnded { value in
                let (x, y) = (value.translation.width, value.translation.height)
                if y < -120 && abs(y) > abs(x) {
                    decide(.doIt)
                } else if x > 120 {
                    decide(.keep)
                } else if x < -120 {
                    decide(.toss)
                } else {
                    withAnimation(.snappy) { drag = .zero }
                }
            }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            ButtonRow(spacing: 16, alignment: .center) {
                Button(role: .destructive) { decide(.toss) } label: {
                    Label("Toss", systemImage: "trash")
                }
                .help(Text("Move it to the Trash (←)"))
                Button { decide(.keep) } label: {
                    Label("Keep", systemImage: "tray.full")
                }
                .help(Text("Keep it in Later (→)"))
                Button { decide(.doIt) } label: {
                    Label("Do", systemImage: "checklist")
                }
                .buttonStyle(.borderedProminent)
                .help(Text("Add a next action for it (↑)"))
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            if let lastTossed {
                Button("Undo Toss of “\(lastTossed.item.displayTitle)”") { undoToss(lastTossed) }
                    .font(.callout)
                    .buttonStyle(.borderless)
            }
            Text(Self.hint)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    static var hint: LocalizedStringKey {
        #if os(macOS)
        "Press ↑ to do, → to keep, ← to toss. Tossed saves go to the Trash."
        #else
        "Swipe up to do, right to keep, left to toss. Tossed saves go to the Trash."
        #endif
    }

    private var finished: some View {
        ContentUnavailableView {
            if cards.isEmpty {
                Label("Nothing to Review", systemImage: "checkmark.circle")
            } else {
                Label("Review Done", systemImage: "checkmark.circle")
            }
        } description: {
            if cards.isEmpty {
                Text("New, upcoming and forgotten saves will show up here each week.")
            } else {
                VStack(spacing: 6) {
                    Text("\(tally.done) to do · \(tally.kept) kept · \(tally.tossed) tossed")
                    if tally.tossed > 0 {
                        Text("Tossed saves wait in the Trash for 30 days.")
                    }
                }
            }
        } actions: {
            Button("Check Again") {
                Task { await load() }
            }
        }
        // A review worked through to the end is a good moment to ask for a rating.
        .requestsReview(after: !cards.isEmpty && index >= cards.count)
    }

    private func decide(_ decision: Decision) {
        guard index < cards.count else { return }
        let card = cards[index]
        let (items, actions) = (services.items, services.actions)
        lastTossed = nil
        switch decision {
        case .doIt:
            tally.done += 1
            let suggestion = ActionSuggester.suggestions(for: card.item.digest).first
                ?? SuggestedAction(title: String(localized: "Follow up: \(card.item.displayTitle)"), itemID: card.item.id)
            performEdit {
                try await items.setStatus(.active, forItem: card.id)
                _ = try await actions.accept(suggestion)
            }
        case .keep:
            tally.kept += 1
            performEdit {
                try await items.setStatus(.active, forItem: card.id)
                try await items.markOpened(card.id)
            }
        case .toss:
            tally.tossed += 1
            lastTossed = card
            performEdit { try await items.setStatus(.trashed, forItem: card.id) }
        }
        withAnimation(.snappy) {
            drag = .zero
            index += 1
        }
    }

    private func undoToss(_ card: ReviewCard) {
        tally.tossed -= 1
        lastTossed = nil
        let (items, id, status) = (services.items, card.id, card.item.status)
        performEdit { try await items.setStatus(status, forItem: id) }
    }

    private func load() async {
        cards = (try? await services.items.reviewQueue()) ?? []
        index = 0
        tally = Tally()
        lastTossed = nil
        isLoaded = true
    }
}

private struct ReviewCardView: View {
    let card: ReviewCard
    /// A big window's card: larger type and more of its summary.
    var isLarge = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            reasonLabel
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.tint)
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: card.item.kind.symbolName)
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(card.item.displayTitle)
                    .font(isLarge ? .title.bold() : .title3.bold())
                    .lineLimit(3)
            }
            if let subtitle = card.item.subtitle, subtitle != card.item.summary {
                Text(subtitle).foregroundStyle(.secondary).lineLimit(1)
            }
            if let summary = card.item.summary, !summary.isEmpty {
                Text(summary)
                    .font(isLarge ? .title3 : .body)
                    .lineLimit(isLarge ? 12 : 5)
            }
            Spacer(minLength: 0)
            if let intent = card.item.intent ?? card.item.suggestedIntent {
                Label(intent.title, systemImage: intent.symbolName)
                    .font(.caption)
                    .foregroundStyle(intent.tint)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.regularMaterial, in: .rect(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.separator, lineWidth: 0.5))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var reasonLabel: some View {
        switch card.reason {
        case .new:
            Label("New this week", systemImage: "sparkle")
        case .comingUp(let date):
            Label("Coming up \(date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))", systemImage: "calendar")
        case .hasActions(let count):
            Label("\(count) open actions", systemImage: "checklist")
        case .stale:
            Label("Not opened in a while", systemImage: "clock")
        }
    }
}
