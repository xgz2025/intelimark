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

/// Button titles whose English word means something else elsewhere in the app, kept
/// apart in the String Catalog so each language says the right thing.
enum ButtonTitle {
    /// "Done" ending a task (a sheet, selecting), not the Done list ("已完成"): "完成".
    static var done: String {
        String(localized: "Done (button)", defaultValue: "Done", comment: "A button that ends a task, not the Done list")
    }
}
