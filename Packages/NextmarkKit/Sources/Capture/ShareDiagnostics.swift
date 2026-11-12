//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

#if DEBUG
import Foundation
import Model

/// In development builds only, never in the App Store's: what the share extension was
/// handed and what it made of it (each attachment's types, whether Safari's page script
/// ran, the link's site; never the words or the address beyond its site). An extension's
/// log doesn't reach the app's Xcode console, so it's kept in the App Group and the app
/// writes it to its own console when it next comes to the front.
public enum ShareDiagnostics {
    public static var defaultURL: URL { AppGroup.containerURL.appending(path: "share-diagnostics.log") }

    public static func note(_ line: String, file: URL = defaultURL) {
        let data = Data("\(Date().formatted(.iso8601)) \(line)\n".utf8)
        if let handle = try? FileHandle(forWritingTo: file) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
        }
    }

    /// What was noted since the last time, and forgotten.
    public static func take(file: URL = defaultURL) -> String? {
        guard let data = try? Data(contentsOf: file), let text = String(data: data, encoding: .utf8), !text.isEmpty else { return nil }
        try? FileManager.default.removeItem(at: file)
        return text
    }
}
#endif
