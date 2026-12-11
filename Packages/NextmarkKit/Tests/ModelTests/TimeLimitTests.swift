//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Foundation
import Testing
import Model

struct TimeLimitTests {
    // A limit far longer than the work, for the tests that aren't about the limit: on a
    // CI machine running every suite at once, image analysis can hold the shared threads
    // for several seconds (7.6 s seen), and the work can't even start until one is free,
    // while the limit's dispatch timer fires on time, as it's meant to.
    static let roomy: TimeInterval = 120

    @Test func fastWorkReturnsItsResult() async throws {
        #expect(try await withTimeLimit(Self.roomy) { 42 } == 42)
    }

    /// How long the slow work takes: far longer than the limit, and far longer than a busy
    /// CI machine can delay this test's resumption (15.6 s seen with every suite running at
    /// once), so "well before the work would end" can't be confused with a slow machine.
    static let slowWork: TimeInterval = 180

    @Test func slowWorkGivesUpOnTime() async {
        let start = Date()
        await #expect(throws: TimeLimitExceeded.self) {
            // Ignores cancellation, like a framework call that never checks. A wait that
            // holds no thread: a busy loop took one of the few the whole test run
            // shares, and the limit's timer woke late behind it.
            try await withTimeLimit(0.2) {
                await withCheckedContinuation { (finished: CheckedContinuation<Void, Never>) in
                    DispatchQueue.global().asyncAfter(deadline: .now() + Self.slowWork) { finished.resume() }
                }
                return 1
            }
        }
        // The throw says the limit won; the time says it won well before the work would
        // have ended (under a third of it), however long the machine held this test back.
        #expect(Date().timeIntervalSince(start) < Self.slowWork / 3)
    }

    @Test func errorsArePassedOn() async {
        struct Failure: Error {}
        await #expect(throws: Failure.self) {
            try await withTimeLimit(Self.roomy) { () async throws -> Int in throw Failure() }
        }
    }
}
