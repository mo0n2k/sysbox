import AppKit
import SwiftUI

/// How the panel looks. The default values are the default look.
struct Theme: Equatable {
    enum Background: String, CaseIterable {
        case solid, seeThrough = "see-through", frosted, none
    }

    enum Typeface: String, CaseIterable {
        case monospaced, standard, rounded, serif
    }

    enum GapPlace: String, CaseIterable {
        case left, center, right
    }

    enum Corners: String, CaseIterable {
        case rounded, pixel
    }

    enum Bars: String, CaseIterable {
        case smooth, segments, blocks
    }

    enum Graph: String, CaseIterable {
        case line, columns, blocks
    }

    enum Separator: String, CaseIterable {
        case none, line, dashed
    }

    /// A picture behind the stats.
    enum Backdrop: String, CaseIterable {
        case none, aurora
    }

    /// What moves while animation is on.
    enum Motion: String, CaseIterable {
        /// Whatever goes with the rest of the look.
        case automatic
        case still, glow, gap, cursor, sweep, drift

        /// Draws the panel again many times a second, instead of now and then.
        var isConstant: Bool { self == .glow || self == .gap || self == .drift }
    }

    /// Allowed values, for the sliders and for files from elsewhere.
    enum Limits {
        static let opacity = 0.1...1.0
        static let cornerRadius = 0.0...32.0
        static let border = 0.0...1.0
        static let borderWidth = 0.5...4.0
        static let gapSize = 0.5...4.0
        static let textSize = 9.0...18.0
        static let spacing = 0.5...1.6
        static let width = 0.85...2.0
        static let barSize = 1.0...4.0
        static let glow = 0.0...1.0
    }

    var background = Background.seeThrough
    /// Of the background color, when see-through or frosted.
    var opacity = 0.82
    var backgroundColor = ThemeColor(red: 0.04, green: 0.045, blue: 0.055)
    var cornerRadius = 10.0
    /// How strong the border is.
    var border = 0.08
    /// Leaves the border open in one place at the top, like a box in a terminal menu.
    var hasGap = false
    /// Puts the panel's name in that gap.
    var hasTitle = false
    var gapPlace = GapPlace.left
    /// Relative to the default size. Around a name, this is the space next to it.
    var gapSize = 1.0
    var borderWidth = 1.0
    var isDashed = false
    /// The text color, if there is none.
    var outlineColor: ThemeColor?
    /// Pixel corners go in steps, which get larger with `cornerRadius`.
    var corners = Corners.rounded
    /// A zigzag at the bottom, like torn paper.
    var isTorn = false
    /// A sharp shadow to the bottom right.
    var hasShadow = false
    /// Of the outline and the headings. Values stay sharp.
    var glow = 0.0
    var accentColor = ThemeColor(red: 0.62, green: 0.82, blue: 0.98)
    var textColor = ThemeColor(red: 1, green: 1, blue: 1)
    var typeface = Typeface.monospaced
    var textSize = 11.0
    /// Relative to the default spacing.
    var spacing = 1.0
    /// Relative to the default width. The panel also gets wider with larger text.
    var width = 1.0
    var bars = Bars.smooth
    /// How thick bars are, relative to the default.
    var barSize = 1.0
    /// The part of a bar above 80% is red, where a high value is a warning.
    var hasRedZone = false
    var graph = Graph.line
    /// Of bars and graphs. The accent color, if there is none.
    var barColor: ThemeColor?
    /// Dots between a name and its value.
    var hasLeaders = false
    /// Between the stats of one panel.
    var separator = Separator.none
    var backdrop = Backdrop.none
    var motion = Motion.automatic

    static let standard = Theme()

    var borderStyle: StrokeStyle {
        StrokeStyle(lineWidth: borderWidth, dash: isDashed ? [3 + 2 * borderWidth, 2 + 2 * borderWidth] : [])
    }

    // MARK: Motion

    /// Whether this look has what a motion needs.
    func allows(_ motion: Motion) -> Bool {
        switch motion {
        case .automatic, .still, .cursor: true
        // The halo breathes as a whole, and a shadow shouldn't.
        case .glow: glow > 0 && border > 0 && shadowOffset == 0
        // A moving glow would have to be drawn again for each frame.
        case .gap: border > 0 && glow == 0
        case .sweep: bars != .smooth
        case .drift: backdrop != .none
        }
    }

    /// The motion while animation is on.
    var activeMotion: Motion {
        guard motion == .automatic else { return allows(motion) ? motion : .still }
        if allows(.drift) { return .drift }
        if allows(.glow) { return .glow }
        if hasGap, allows(.gap) { return .gap }
        if bars == .segments { return .sweep }
        // Like an old game or a terminal.
        let isTerminal = typeface == .monospaced && cornerRadius == 0 && corners == .rounded && !isTorn
        return bars == .blocks || isTerminal ? .cursor : .still
    }

    /// Whether the look is made for motion, so that picking it turns animation on.
    var isMadeToMove: Bool { backdrop != .none }

    var travelingGap: CGFloat { (28 * scale * gapSize).rounded() }

    // MARK: Colors

    var accent: Color { accentColor.color }
    var text: Color { textColor.color.opacity(needsOutline ? 1 : 0.9) }
    var dimText: Color { textColor.color.opacity(needsOutline ? 0.88 : 0.6) }
    var track: Color { textColor.color.opacity(needsOutline ? 0.35 : 0.12) }
    var borderColor: Color { (outlineColor ?? textColor).color.opacity(border) }
    var drawing: Color { (barColor ?? accentColor).color }
    static let red = ThemeColor(red: 1, green: 0.24, blue: 0.16)
    static let redZone = 0.8

    // MARK: Sizes

    private var scale: Double { textSize / 11 }
    var columnWidth: CGFloat { (214 * width * scale).rounded() }
    var columnSpacing: CGFloat { (32 * spacing).rounded() }
    var padding: CGFloat { (18 * spacing).rounded() }
    var showsGap: Bool { hasGap && border > 0 }
    var showsTitle: Bool { showsGap && hasTitle }
    /// Half of the title is above the border.
    var titleInset: CGFloat { showsTitle ? (headerHeight / 2).rounded(.up) : 0 }
    var topPadding: CGFloat { showsTitle ? max(padding, titleInset + 14) : padding }
    var bottomPadding: CGFloat { padding + (isTorn ? PanelShape.toothHeight : 0) }
    var shadowOffset: CGFloat { hasShadow && background != .none ? 5 : 0 }
    /// How far glow and shadow reach out of the panel. They never count for its size or place.
    var haloRoom: CGFloat { glow > 0 && border > 0 ? 12 : shadowOffset }
    var moduleSpacing: CGFloat { (24 * spacing).rounded() }
    var rowSpacing: CGFloat { (8 * spacing).rounded() }
    /// Between a row and its own bar.
    var meterSpacing: CGFloat { (rowSpacing * 0.4).rounded() }
    var rowHeight: CGFloat { (14 * scale).rounded(.up) }
    var headerHeight: CGFloat { (16 * scale).rounded(.up) }
    var graphHeight: CGFloat { (28 * scale).rounded() }
    var barHeight: CGFloat { max((3 * scale * barSize).rounded(), 2) }

    @MainActor var font: Font { Font(FontCache.font(typeface, size: textSize)) }
    private var headerSize: Double { textSize * 13 / 11 }
    @MainActor var headerFont: Font { Font(FontCache.font(typeface, size: headerSize, weight: .medium)) }

    /// Where the border is open, for a panel of this width. The title lines up with the
    /// text below it, unless the corners are too round.
    @MainActor
    func gap(for title: String?, width: CGFloat) -> ClosedRange<CGFloat> {
        let space = 6.0
        let edge = max(cornerRadius, padding - space)
        let length = title.map { FontCache.width(of: $0, typeface, size: headerSize, weight: .medium) + 2 * space * gapSize }
            ?? 40 * scale * gapSize
        let room = max(width - 2 * edge, 0)
        let gap = min(length, room)
        let start = switch gapPlace {
        case .left: edge
        case .center: (width - gap) / 2
        case .right: width - edge - gap
        }
        return start...start + gap
    }

    // MARK: Readability

    /// Text gets a soft outline when little or nothing is behind it.
    var needsOutline: Bool { background == .none || background == .seeThrough && opacity < 0.5 }
    /// Blurring these takes much more work than everything else.
    var hasSoftShadows: Bool { needsOutline || glow > 0 }
    var outline: Color { textColor.luminance > 0.4 ? .black : .white }

    /// Whether the text stands out from the background, on a white and on a black wallpaper.
    var isReadable: Bool {
        guard !needsOutline else { return true }
        let covers = background == .solid ? 1 : opacity
        // Frosted glass is never as light or dark as the wallpaper itself.
        let wallpapers = background == .frosted ? [0.25, 0.6] : [0, 1.0]
        return wallpapers.allSatisfy { wallpaper in
            let behind = backgroundColor.mixed(with: ThemeColor(red: wallpaper, green: wallpaper, blue: wallpaper), share: 1 - covers)
            return textColor.contrast(with: behind) >= 4.5 && accentColor.contrast(with: behind) >= 2.5
        }
    }
}

struct ThemeColor: Equatable {
    var red: Double
    var green: Double
    var blue: Double

    init(red: Double, green: Double, blue: Double) {
        // Steps of 1/255, so that a saved color comes back exactly.
        func step(_ value: Double) -> Double { (min(max(value.isFinite ? value : 0, 0), 1) * 255).rounded() / 255 }
        self.red = step(red)
        self.green = step(green)
        self.blue = step(blue)
    }

    /// Reads "#9ED1FA".
    init?(hex: String) {
        guard hex.utf8.count == 7, hex.hasPrefix("#"), hex.dropFirst().allSatisfy(\.isHexDigit),
              let number = Int(hex.dropFirst(), radix: 16) else { return nil }
        self.init(red: Double(number >> 16) / 255, green: Double(number >> 8 & 0xFF) / 255, blue: Double(number & 0xFF) / 255)
    }

    init?(_ color: NSColor) {
        guard let color = color.usingColorSpace(.sRGB) else { return nil }
        self.init(red: color.redComponent, green: color.greenComponent, blue: color.blueComponent)
    }

    var hex: String {
        String(format: "#%02X%02X%02X", Int((red * 255).rounded()), Int((green * 255).rounded()), Int((blue * 255).rounded()))
    }

    var color: Color { Color(.sRGB, red: red, green: green, blue: blue) }

    func mixed(with other: ThemeColor, share: Double) -> ThemeColor {
        ThemeColor(
            red: red + (other.red - red) * share, green: green + (other.green - green) * share, blue: blue + (other.blue - blue) * share
        )
    }

    /// 0 for black, 1 for white, as in the web's contrast rules.
    var luminance: Double {
        func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// 1 for the same color, 21 for black on white.
    func contrast(with other: ThemeColor) -> Double {
        (max(luminance, other.luminance) + 0.05) / (min(luminance, other.luminance) + 0.05)
    }
}

/// Fonts and text widths, made once per size.
@MainActor
enum FontCache {
    private struct Key: Hashable {
        var typeface: Theme.Typeface
        var size: Double
        var weight: Double
    }

    private static var fonts: [Key: NSFont] = [:]
    private static var widths: [Key: [String: CGFloat]] = [:]

    /// Digits always have the same width, whatever the typeface.
    static func font(_ typeface: Theme.Typeface, size: Double, weight: NSFont.Weight = .regular) -> NSFont {
        let key = Key(typeface: typeface, size: size, weight: weight.rawValue)
        if let known = fonts[key] { return known }
        let design: NSFontDescriptor.SystemDesign = switch typeface {
        case .monospaced: .monospaced
        case .standard: .default
        case .rounded: .rounded
        case .serif: .serif
        }
        let base = NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight).fontDescriptor
        let digits = base.withDesign(design) ?? base
        let font = NSFont(descriptor: digits.addingAttributes([.featureSettings: [[
            NSFontDescriptor.FeatureKey.typeIdentifier: kNumberSpacingType,
            NSFontDescriptor.FeatureKey.selectorIdentifier: kMonospacedNumbersSelector,
        ]]]), size: size) ?? .monospacedSystemFont(ofSize: size, weight: weight)
        // Sliders try many sizes.
        if fonts.count > 40 { (fonts, widths) = ([:], [:]) }
        fonts[key] = font
        return font
    }

    static func width(of text: String, _ typeface: Theme.Typeface, size: Double, weight: NSFont.Weight = .regular) -> CGFloat {
        let key = Key(typeface: typeface, size: size, weight: weight.rawValue)
        if let known = widths[key]?[text] { return known }
        let width = NSAttributedString(string: text, attributes: [.font: font(typeface, size: size, weight: weight)]).size().width.rounded(.up)
        widths[key, default: [:]][text] = width
        return width
    }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme()
}

private struct HidesNamesKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The module's name is in the border, so its header leaves it out.
    var hidesNames: Bool {
        get { self[HidesNamesKey.self] }
        set { self[HidesNamesKey.self] = newValue }
    }


    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}
