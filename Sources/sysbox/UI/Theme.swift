import SwiftUI

/// The default look.
enum Theme {
    static let accent = Color(red: 0.62, green: 0.82, blue: 0.98)
    static let text = Color.white.opacity(0.9)
    static let dimText = Color.white.opacity(0.6)
    static let track = Color.white.opacity(0.12)
    static let background = Color(red: 0.04, green: 0.045, blue: 0.055)
    static let backgroundOpacity = 0.82
    static let border = Color.white.opacity(0.08)

    static let font = Font.system(size: 11, design: .monospaced)
    static let headerFont = Font.system(size: 13, weight: .medium, design: .monospaced)

    static let columnWidth: CGFloat = 214
    static let columnSpacing: CGFloat = 32
    static let padding: CGFloat = 18
    static let cornerRadius: CGFloat = 10
    static let moduleSpacing: CGFloat = 24
    static let rowSpacing: CGFloat = 8
    static let rowHeight: CGFloat = 14
}
