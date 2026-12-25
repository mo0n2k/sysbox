import Foundation

/// Turns readings into text. A missing reading is always "n/a".
enum Format {
    static let missing = "n/a"

    static func percent(_ fraction: Double?) -> String {
        guard let fraction, fraction.isFinite else { return missing }
        return "\(Int((min(max(fraction, 0), 1) * 100).rounded()))%"
    }

    /// Memory sizes, 1 GB = 1024³ bytes as in Activity Monitor.
    static func gigabytes(_ bytes: UInt64?) -> String {
        guard let bytes else { return missing }
        return String(format: "%.1f GB", Double(bytes) / 1_073_741_824)
    }

    static func load(_ value: Double?) -> String {
        guard let value, value.isFinite else { return missing }
        return String(format: "%.2f", value)
    }

    /// 0 means the cores didn't run at all, so they had no speed to report.
    static func clock(megahertz: Double?) -> String {
        guard let megahertz, megahertz.isFinite, megahertz >= 0 else { return missing }
        return megahertz == 0 ? "idle" : String(format: "%.2f GHz", megahertz / 1000)
    }

    static func temperature(_ celsius: Double?, unit: TemperatureUnit = .celsius) -> String {
        guard let celsius, celsius.isFinite else { return missing }
        return "\(Int(unit.convert(celsius: celsius).rounded()))\(unit.symbol)"
    }
}

enum TemperatureUnit {
    case celsius, fahrenheit

    var symbol: String { self == .celsius ? "°C" : "°F" }

    func convert(celsius: Double) -> Double {
        self == .celsius ? celsius : celsius * 9 / 5 + 32
    }
}
