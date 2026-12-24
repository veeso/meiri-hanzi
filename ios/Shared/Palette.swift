// SPDX-License-Identifier: MPL-2.0

import SwiftUI

extension Color {
    static let vermilion = Color(red: 222.0 / 255, green: 41.0 / 255, blue: 16.0 / 255)
}

extension Color {
    /// Rice paper behind the Home Screen widget.
    static let paper = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: 0x26211D) : UIColor(hex: 0xFBF7F0) })
    /// Ink for the character and text on the paper.
    static let ink = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: 0xF4EDE3) : UIColor(hex: 0x1F1B18) })
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
