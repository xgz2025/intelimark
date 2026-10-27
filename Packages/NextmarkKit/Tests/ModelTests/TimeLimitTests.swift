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
    @Test func fastWorkReturnsItsResult() async throws {
        #expect(try await withTimeLimit(5) { 42 } == 42)
    }

    @Test func slowWorkGivesUpOnTime() async {
        let start = Date()
        await #expect(throws: TimeLimitExceeded.self) {
            // Ignores cancellation, like a framework call that never checks. A wait that
            // holds no thread: a busy loop took one of the few the whole test run
            // shares, and the limit's timer woke late behind it.
            try await withTimeLimit(0.2) {
                await withCheckedContinuation { (finished: CheckedContinuation<Void, Never>) in
                    DispatchQueue.global().asyncAfter(deadline: .now() + 20) { finished.resume() }
                }
                return 1
            }
        }
        // Well before the work would end (the throw says the limit won). Loose: on a CI
        // machine running every suite at once, image analysis can hold the shared
        // threads for seconds, and this test resumes only when one is free.
        #expect(Date().timeIntervalSince(start) < 15)
    }

    @Test func errorsArePassedOn() async {
        struct Failure: Error {}
        await #expect(throws: Failure.self) {
            try await withTimeLimit(5) { () async throws -> Int in throw Failure() }
        }
    }
}
