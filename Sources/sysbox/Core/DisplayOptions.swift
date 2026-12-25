import SwiftUI

/// How numbers and graphs are shown.
struct DisplayOptions: Equatable {
    static let graphChoices = [30, 60, 120, 240]

    var temperature = TemperatureUnit.celsius
    var speed = SpeedUnit.bytes
    /// How many readings a graph shows.
    var graphReadings = 60

    /// A graph's length in time, such as "2 minutes".
    static func graphLength(readings: Int, refreshSeconds: Int) -> String {
        let seconds = readings * refreshSeconds
        guard seconds >= 60 else { return "\(seconds) seconds" }
        let minutes = Double(seconds) / 60
        let number = minutes == minutes.rounded() ? String(Int(minutes)) : String(format: "%.1f", minutes)
        return minutes == 1 ? "1 minute" : "\(number) minutes"
    }
}

private struct DisplayOptionsKey: EnvironmentKey {
    static let defaultValue = DisplayOptions()
}

extension EnvironmentValues {
    var display: DisplayOptions {
        get { self[DisplayOptionsKey.self] }
        set { self[DisplayOptionsKey.self] = newValue }
    }
}
