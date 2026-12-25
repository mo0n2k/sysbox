import Foundation
import IOKit.ps

/// The battery of the Mac or of something connected to it.
struct DeviceBattery: Equatable {
    /// Earbuds, which each have a battery.
    struct Sides: Equatable {
        var left: Double?
        var right: Double?
    }

    /// What it is, such as "airpods". Never its own name, which often holds a person's name.
    var label: String
    /// The lower one of two earbuds.
    var fraction: Double?
    var isCharging = false
    /// Only when the two differ.
    var sides: Sides?

    var value: String {
        guard let sides else { return Format.percent(fraction) }
        return "L \(Format.percent(sides.left)) R \(Format.percent(sides.right))"
    }

    /// Everything in macOS's list that is there now: the Mac first, then the accessories,
    /// always in the same order.
    static func list(from sources: [[String: Any]]) -> [DeviceBattery] {
        let sorted = sources.filter(isThere).map { (source: $0, key: order($0)) }.sorted { $0.key < $1.key }
        var counts: [String: Int] = [:]
        return sorted.map { source, _ in
            var device = DeviceBattery(source)
            let count = counts[device.label, default: 0] + 1
            counts[device.label] = count
            if count > 1 { device.label += " \(count)" }
            return device
        }
    }

    private init(_ source: [String: Any]) {
        let parts = source["Combined Parts"] as? [[String: Any]] ?? []
        let base = Self.baseLabel(source, hasSides: !parts.isEmpty)
        let sides = Dictionary(parts.compactMap { part in (part["Part Identifier"] as? String).map { ($0, part) } }) { $1 }
        if let left = sides["Left"], let right = sides["Right"] {
            label = base
            let both = Sides(left: Self.fraction(left), right: Self.fraction(right))
            fraction = [both.left, both.right].compactMap(\.self).min()
            isCharging = Self.isCharging(left) && Self.isCharging(right)
            self.sides = both.left == both.right ? nil : both
        } else {
            let side = (parts.first ?? source)["Part Identifier"] as? String
            label = side == "Left" || side == "Right" ? "\(base) \(side!.lowercased())" : base
            fraction = Self.fraction(source)
            isCharging = Self.isCharging(source)
        }
    }

    init(label: String, fraction: Double?, isCharging: Bool = false, sides: Sides? = nil) {
        (self.label, self.fraction, self.isCharging, self.sides) = (label, fraction, isCharging, sides)
    }

    // MARK: Reading a description

    private static func isThere(_ source: [String: Any]) -> Bool {
        source[kIOPSIsPresentKey] as? Bool != false && source[kIOPSPowerSourceStateKey] as? String != kIOPSOffLineValue
    }

    private static func fraction(_ source: [String: Any]) -> Double? {
        guard let current = source[kIOPSCurrentCapacityKey] as? Int, let full = source[kIOPSMaxCapacityKey] as? Int,
              full > 0, (0...full).contains(current) else { return nil }
        return Double(current) / Double(full)
    }

    private static func isCharging(_ source: [String: Any]) -> Bool { source[kIOPSIsChargingKey] as? Bool == true }

    private static let apple = 76
    /// Apple also sells Beats under its vendor ID, so only these are called AirPods.
    private static let airPods: Set = [
        0x2002, 0x200F, 0x2013, 0x2019, 0x201B, 0x200E, 0x2014, 0x2024, 0x2027, 0x200A, 0x201F,
    ]

    private static func baseLabel(_ source: [String: Any], hasSides: Bool) -> String {
        switch source[kIOPSTypeKey] as? String {
        case kIOPSInternalBatteryType: return "macbook"
        case kIOPSUPSType: return "ups"
        default: break
        }
        let category = source["Accessory Category"] as? String ?? ""
        let isAirPods = source["Vendor ID"] as? Int == apple && (source["Product ID"] as? Int).map(airPods.contains) == true
        switch category {
        case "Audio Battery Case": return isAirPods ? "airpods case" : "earbuds case"
        case "Headset", "Headphone": return isAirPods ? "airpods" : hasSides ? "earbuds" : "headphones"
        case "HearingAid": return "hearing aid"
        case "Game Controller": return "controller"
        default:
            // A type that Apple adds later still shows up.
            let isName = (1...20).contains(category.count) && category.allSatisfy { $0.isASCII && ($0.isLetter || $0 == " ") }
            return isName ? category.lowercased() : "device"
        }
    }

    private static let ranks = ["Headset", "Headphone", "Audio Battery Case", "Watch"]

    private static func order(_ source: [String: Any]) -> String {
        let type = source[kIOPSTypeKey] as? String
        let category = source["Accessory Category"] as? String ?? ""
        let rank = type == kIOPSInternalBatteryType ? 0 : type == kIOPSUPSType ? 1 : 2 + (ranks.firstIndex(of: category) ?? ranks.count)
        let id = source["Accessory Identifier"] as? String ?? ""
        return [String(rank), category, id, source["Part Identifier"] as? String ?? ""].joined(separator: "\u{1}")
    }
}
