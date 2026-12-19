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
@testable import Pipeline

/// The text search keeps of a reading copy on disk (1.1.1).
struct CopyTextIndexTests {
    func itemDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "CopyTextIndexTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: ReadingCopy.directory(inItemDirectory: url), withIntermediateDirectories: true)
        return url
    }

    @Test func aCopysPageIsRead() throws {
        let directory = try itemDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let page = "<html><body><article class=\"lw-article\"><header><h1>Title</h1></header>"
            + "<div class=\"lw-body\"><p>Deep inside: saffron risotto.</p></div></article></body></html>"
        try Data(page.utf8).write(to: ReadingCopy.directory(inItemDirectory: directory).appending(path: ReadingCopy.documentName))
        #expect(PipelineRunner.copyText(inItemDirectory: directory) == "Deep inside: saffron risotto.")
    }

    @Test func noCopyGivesNoText() throws {
        let directory = try itemDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        #expect(PipelineRunner.copyText(inItemDirectory: directory) == nil)
    }
}
