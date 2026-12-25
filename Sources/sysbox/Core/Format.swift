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
}
