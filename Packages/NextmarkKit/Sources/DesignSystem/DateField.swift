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

/// A date, and optionally its time, to choose. On iPhone and iPad the system's own picker.
/// On the Mac the date reads as it does on iPhone, in each language's own words ("Jan 1,
/// 2027", "2027年1月1日"), and opens a calendar: the Mac's date field writes some languages'
/// dates with spaces for its digits ("2027/ 1/ 1"). The time stays the Mac's own field.
public struct DateField: View {
    private let title: Text
    @Binding private var selection: Date
    private let range: PartialRangeFrom<Date>?
    private let components: DatePickerComponents
    private let showsTitle: Bool
    #if os(macOS)
    @State private var showsCalendar = false
    #endif

    public init(
        _ titleKey: LocalizedStringKey, selection: Binding<Date>, in range: PartialRangeFrom<Date>? = nil,
        displayedComponents: DatePickerComponents, showsTitle: Bool = true
    ) {
        title = Text(titleKey)
        _selection = selection
        self.range = range
        components = displayedComponents
        self.showsTitle = showsTitle
    }

    public var body: some View {
        #if os(macOS)
        if showsTitle {
            LabeledContent { fields } label: { title }
        } else {
            fields.accessibilityLabel(title)
        }
        #else
        picker(components)
            .labelsHidden(!showsTitle)
        #endif
    }

    @ViewBuilder
    private func picker(_ shown: DatePickerComponents) -> some View {
        if let range {
            DatePicker(selection: $selection, in: range, displayedComponents: shown) { title }
        } else {
            DatePicker(selection: $selection, displayedComponents: shown) { title }
        }
    }

    #if os(macOS)
    private var fields: some View {
        HStack(spacing: 8) {
            if components.contains(.date) {
                Button {
                    showsCalendar = true
                } label: {
                    Text(selection, format: .dateTime.year().month(.abbreviated).day())
                        .monospacedDigit()
                }
                .accessibilityHint(Text("Shows a calendar"))
                .popover(isPresented: $showsCalendar, arrowEdge: .bottom) {
                    picker(.date)
                        .datePickerStyle(.graphical)
                        .labelsHidden()
                        .padding(12)
                }
            }
            if components.contains(.hourAndMinute) {
                picker(.hourAndMinute)
                    .datePickerStyle(.stepperField)
                    .labelsHidden()
                    .fixedSize()
            }
        }
    }
    #endif
}

private extension View {
    @ViewBuilder
    func labelsHidden(_ hidden: Bool) -> some View {
        if hidden { labelsHidden() } else { self }
    }
}
