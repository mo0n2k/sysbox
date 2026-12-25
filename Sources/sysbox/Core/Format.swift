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

    /// Disk and traffic sizes, 1 GB = 1000³ bytes as in Finder.
    static func decimalBytes(_ bytes: Double?) -> String {
        scaled(bytes, units: ["B", "KB", "MB", "GB", "TB"])
    }

    static func speed(_ bytesPerSecond: Double?, unit: SpeedUnit = .bytes) -> String {
        switch unit {
        case .bytes: scaled(bytesPerSecond, units: ["B/s", "KB/s", "MB/s", "GB/s"])
        case .bits: scaled(bytesPerSecond.map { $0 * 8 }, units: ["bit/s", "kbit/s", "Mbit/s", "Gbit/s"])
        }
    }

    private static func scaled(_ value: Double?, units: [String]) -> String {
        guard var value, value.isFinite, value >= 0 else { return missing }
        var unit = 0
        // 999.95 would round to 1000.0.
        while value >= (unit == 0 ? 999.5 : 999.95), unit < units.count - 1 {
            value /= 1000
            unit += 1
        }
        return String(format: unit == 0 ? "%.0f %@" : "%.1f %@", value, units[unit])
    }

    /// At most 9 characters, for two speeds on one line.
    static func shortSpeed(_ bytesPerSecond: Double?, unit: SpeedUnit = .bytes) -> String {
        switch unit {
        case .bytes: short(bytesPerSecond, units: ["B/s", "KB/s", "MB/s", "GB/s"])
        case .bits: short(bytesPerSecond.map { $0 * 8 }, units: ["b/s", "kb/s", "Mb/s", "Gb/s"])
        }
    }

    /// At most 7 characters.
    static func shortBytes(_ bytes: Double?) -> String {
        short(bytes, units: ["B", "KB", "MB", "GB", "TB"])
    }

    /// Three digits: 2.14, 21.4, 214.
    private static func short(_ value: Double?, units: [String]) -> String {
        guard var value, value.isFinite, value >= 0 else { return missing }
        var unit = 0
        while value >= 999.5, unit < units.count - 1 {
            value /= 1000
            unit += 1
        }
        let digits = unit == 0 || value >= 99.95 ? 0 : value >= 9.995 ? 1 : 2
        return String(format: "%.\(digits)f %@", value, units[unit])
    }

    static func watts(_ value: Double?) -> String {
        guard let value, value.isFinite else { return missing }
        return String(format: "%.1f W", value)
    }

    static func hoursAndMinutes(_ minutes: Int?) -> String {
        guard let minutes, minutes >= 0 else { return missing }
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    static func uptime(_ seconds: Double?) -> String {
        guard let seconds, seconds.isFinite, seconds >= 0 else { return missing }
        let minutes = Int(seconds) / 60
        let (days, hours) = (minutes / 1440, minutes / 60 % 24)
        return days > 0 ? "\(days)d \(hours)h \(minutes % 60)m" : "\(hours)h \(minutes % 60)m"
    }

    /// 100% is one core, as in Activity Monitor, so this can go higher.
    static func coreShare(_ share: Double?) -> String {
        guard let share, share.isFinite, share >= 0 else { return missing }
        return String(format: "%.1f%%", share * 100)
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

enum TemperatureUnit: String, CaseIterable {
    case celsius, fahrenheit

    var symbol: String { self == .celsius ? "°C" : "°F" }

    func convert(celsius: Double) -> Double {
        self == .celsius ? celsius : celsius * 9 / 5 + 32
    }
}

enum SpeedUnit: String, CaseIterable {
    case bytes, bits
}
