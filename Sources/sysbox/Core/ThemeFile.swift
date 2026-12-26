import Foundation

/// A theme with a name, as saved, imported and exported. It holds nothing but the look.
struct NamedTheme: Equatable, Identifiable {
    var name: String
    var theme: Theme
    /// Whether animation was on when the user saved this look. Built-in themes leave it out.
    var animation: Bool?

    var id: String { name }

    /// Whether picking it turns animation on or off.
    var isAnimated: Bool { animation ?? theme.isMadeToMove }

    /// As in a file, and in the settings.
    var dictionary: [String: Any] {
        var values = theme.dictionary
        values["name"] = name
        values["animate"] = animation
        return values
    }

    /// Trims, drops control characters, and limits the length. `nil` if nothing is left.
    static func cleanName(_ name: String) -> String? {
        let visible = name.unicodeScalars.filter { !CharacterSet.controlCharacters.union(.illegalCharacters).contains($0) }
        let clean = String(String(String.UnicodeScalarView(visible)).trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        return clean.isEmpty ? nil : clean
    }

    static let builtIn = [
        NamedTheme(name: "sysbox", theme: Theme()),
        NamedTheme(name: "glass", theme: Theme(
            background: .frosted, opacity: 0.35, backgroundColor: ThemeColor(red: 0.06, green: 0.07, blue: 0.1),
            cornerRadius: 18, border: 0.16, accentColor: ThemeColor(red: 0.72, green: 0.88, blue: 1), typeface: .standard
        )),
        NamedTheme(name: "paper", theme: Theme(
            background: .solid, opacity: 1, backgroundColor: ThemeColor(red: 0.96, green: 0.95, blue: 0.92),
            cornerRadius: 6, border: 0.12, accentColor: ThemeColor(red: 0.13, green: 0.36, blue: 0.62),
            textColor: ThemeColor(red: 0.08, green: 0.08, blue: 0.1), typeface: .serif
        )),
        NamedTheme(name: "terminal", theme: Theme(
            background: .solid, opacity: 1, backgroundColor: ThemeColor(red: 0.01, green: 0.04, blue: 0.02),
            cornerRadius: 0, border: 0.25, accentColor: ThemeColor(red: 0.3, green: 0.95, blue: 0.45),
            textColor: ThemeColor(red: 0.72, green: 0.96, blue: 0.76)
        )),
        NamedTheme(name: "ember", theme: Theme(
            opacity: 0.88, backgroundColor: ThemeColor(red: 0.09, green: 0.05, blue: 0.04), cornerRadius: 14,
            accentColor: ThemeColor(red: 1, green: 0.62, blue: 0.36), textColor: ThemeColor(red: 1, green: 0.95, blue: 0.9),
            typeface: .rounded
        )),
        NamedTheme(name: "bare", theme: Theme(background: .none, border: 0, accentColor: ThemeColor(red: 1, green: 1, blue: 1))),
        NamedTheme(name: "outline", theme: Theme(
            background: .none, cornerRadius: 8, border: 0.9, hasGap: true, hasTitle: true,
            accentColor: ThemeColor(red: 0.84, green: 0.92, blue: 1)
        )),
        NamedTheme(name: "blueprint", theme: Theme(
            opacity: 0.92, backgroundColor: ThemeColor(red: 0.04, green: 0.17, blue: 0.4), cornerRadius: 3, border: 0.4,
            accentColor: ThemeColor(red: 0.56, green: 0.82, blue: 1), textColor: ThemeColor(red: 0.87, green: 0.94, blue: 1)
        )),
        NamedTheme(name: "receipt", theme: Theme(
            background: .solid, opacity: 1, backgroundColor: ThemeColor(red: 0.98, green: 0.97, blue: 0.94),
            cornerRadius: 0, border: 0.14, isTorn: true, accentColor: ThemeColor(red: 0.1, green: 0.1, blue: 0.11),
            textColor: ThemeColor(red: 0.1, green: 0.1, blue: 0.11), hasLeaders: true, separator: .dashed
        )),
        NamedTheme(name: "gauge", theme: Theme(
            background: .solid, opacity: 1, backgroundColor: ThemeColor(red: 0.02, green: 0.02, blue: 0.02),
            cornerRadius: 5, border: 0.3, borderWidth: 1.5, outlineColor: ThemeColor(red: 1, green: 0.69, blue: 0.1),
            accentColor: ThemeColor(red: 1, green: 0.69, blue: 0.1), textColor: ThemeColor(red: 1, green: 0.9, blue: 0.7),
            bars: .segments, barSize: 2.6, hasRedZone: true, graph: .columns, separator: .line
        )),
        NamedTheme(name: "neon", theme: Theme(
            opacity: 0.7, backgroundColor: ThemeColor(red: 0.05, green: 0.02, blue: 0.1), cornerRadius: 16,
            border: 1, borderWidth: 2, outlineColor: ThemeColor(red: 1, green: 0.25, blue: 0.68), glow: 0.9,
            accentColor: ThemeColor(red: 1, green: 0.5, blue: 0.8), typeface: .rounded,
            barColor: ThemeColor(red: 0.2, green: 0.93, blue: 1)
        )),
        NamedTheme(name: "pixel", theme: Theme(
            background: .solid, opacity: 1, backgroundColor: ThemeColor(red: 0.16, green: 0.12, blue: 0.33), cornerRadius: 12,
            border: 1, borderWidth: 3, outlineColor: ThemeColor(red: 1, green: 0.95, blue: 0.91), corners: .pixel, hasShadow: true,
            accentColor: ThemeColor(red: 1, green: 0.82, blue: 0.25), textColor: ThemeColor(red: 1, green: 0.95, blue: 0.91),
            bars: .blocks, barSize: 2.7, graph: .blocks, barColor: ThemeColor(red: 0.3, green: 0.88, blue: 0.62)
        )),
        NamedTheme(name: "aurora", theme: Theme(
            background: .solid, opacity: 1, backgroundColor: ThemeColor(red: 0.015, green: 0.035, blue: 0.085), cornerRadius: 16, border: 0.22,
            outlineColor: ThemeColor(red: 0.6, green: 0.95, blue: 0.85), accentColor: ThemeColor(red: 0.3, green: 1, blue: 0.68),
            textColor: ThemeColor(red: 0.95, green: 0.98, blue: 1), typeface: .rounded,
            barColor: ThemeColor(red: 0.68, green: 0.46, blue: 1), backdrop: .aurora
        )),
    ]
}

extension Theme {
    /// As in a theme file, and in the settings.
    var dictionary: [String: Any] {
        var values: [String: Any] = [
            "background": background.rawValue, "opacity": opacity, "backgroundColor": backgroundColor.hex,
            "cornerRadius": cornerRadius, "border": border,
            "borderGap": hasGap, "borderTitle": hasTitle,
            "borderGapPlace": gapPlace.rawValue, "borderGapSize": gapSize, "borderWidth": borderWidth, "borderDashed": isDashed, "accentColor": accentColor.hex, "textColor": textColor.hex,
            "font": typeface.rawValue, "textSize": textSize, "spacing": spacing, "width": width,
            "corners": corners.rawValue, "tornEdge": isTorn, "shadow": hasShadow, "glow": glow,
            "bars": bars.rawValue, "barSize": barSize, "redZone": hasRedZone, "graph": graph.rawValue,
            "leaders": hasLeaders, "separator": separator.rawValue,
            "backdrop": backdrop.rawValue, "motion": motion.rawValue,
        ]
        values["borderColor"] = outlineColor?.hex
        values["barColor"] = barColor?.hex
        return values
    }

    /// Never fails: whatever is missing, damaged or unknown keeps its default, and
    /// numbers are brought into their range.
    init(dictionary: [String: Any]) {
        self.init()
        func set<Value>(_ path: WritableKeyPath<Theme, Value>, _ value: Value?) {
            if let value { self[keyPath: path] = value }
        }
        func text(_ key: String) -> String? { dictionary[key] as? String }
        func number(_ key: String, _ range: ClosedRange<Double>) -> Double? {
            guard let value = dictionary[key] as? Double, value.isFinite else { return nil }
            return min(max(value, range.lowerBound), range.upperBound)
        }
        set(\.background, text("background").flatMap(Background.init))
        set(\.opacity, number("opacity", Limits.opacity))
        set(\.backgroundColor, text("backgroundColor").flatMap(ThemeColor.init(hex:)))
        set(\.cornerRadius, number("cornerRadius", Limits.cornerRadius))
        set(\.border, number("border", Limits.border))
        set(\.hasGap, dictionary["borderGap"] as? Bool)
        set(\.hasTitle, dictionary["borderTitle"] as? Bool)
        set(\.gapPlace, text("borderGapPlace").flatMap(GapPlace.init))
        set(\.gapSize, number("borderGapSize", Limits.gapSize))
        set(\.borderWidth, number("borderWidth", Limits.borderWidth))
        set(\.isDashed, dictionary["borderDashed"] as? Bool)
        set(\.accentColor, text("accentColor").flatMap(ThemeColor.init(hex:)))
        set(\.textColor, text("textColor").flatMap(ThemeColor.init(hex:)))
        set(\.typeface, text("font").flatMap(Typeface.init))
        set(\.textSize, number("textSize", Limits.textSize))
        set(\.spacing, number("spacing", Limits.spacing))
        set(\.width, number("width", Limits.width))
        set(\.outlineColor, text("borderColor").flatMap(ThemeColor.init(hex:)))
        set(\.corners, text("corners").flatMap(Corners.init))
        set(\.isTorn, dictionary["tornEdge"] as? Bool)
        set(\.hasShadow, dictionary["shadow"] as? Bool)
        set(\.glow, number("glow", Limits.glow))
        set(\.bars, text("bars").flatMap(Bars.init))
        set(\.barSize, number("barSize", Limits.barSize))
        set(\.hasRedZone, dictionary["redZone"] as? Bool)
        set(\.graph, text("graph").flatMap(Graph.init))
        set(\.barColor, text("barColor").flatMap(ThemeColor.init(hex:)))
        set(\.hasLeaders, dictionary["leaders"] as? Bool)
        set(\.separator, text("separator").flatMap(Separator.init))
        set(\.backdrop, text("backdrop").flatMap(Backdrop.init))
        set(\.motion, text("motion").flatMap(Motion.init))
    }
}

enum ThemeFile {
    enum Problem: Error {
        case tooLarge, notATheme, tooNew

        var message: String {
            switch self {
            case .tooLarge: "That file is too large to be a theme."
            case .notATheme: "That file isn't a sysbox theme."
            case .tooNew: "That theme needs a newer version of sysbox."
            }
        }
    }

    static let maximumBytes = 64 * 1024
    private static let version = 1

    static func data(for theme: NamedTheme) throws -> Data {
        var values = theme.dictionary
        values["sysboxTheme"] = version
        return try JSONSerialization.data(withJSONObject: values, options: [.prettyPrinted, .sortedKeys])
    }

    /// Files can come from anyone, so nothing in them is trusted.
    static func read(_ data: Data) throws(Problem) -> NamedTheme {
        guard data.count <= maximumBytes else { throw .tooLarge }
        guard let values = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let fileVersion = values["sysboxTheme"] as? Int, fileVersion >= 1 else { throw .notATheme }
        guard fileVersion <= version else { throw .tooNew }
        let name = (values["name"] as? String).flatMap(NamedTheme.cleanName) ?? "imported"
        return NamedTheme(name: name, theme: Theme(dictionary: values), animation: values["animate"] as? Bool)
    }

    /// Reads no more than allowed, however large the file is.
    static func read(_ file: URL) throws(Problem) -> NamedTheme {
        guard let handle = try? FileHandle(forReadingFrom: file) else { throw .notATheme }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: maximumBytes + 1) else { throw .notATheme }
        return try read(data)
    }
}
