/// The last `capacity` readings, oldest first. `nil` marks a gap.
struct History: Equatable {
    let capacity: Int
    private(set) var values: [Double?] = []

    init(capacity: Int = DisplayOptions.graphChoices.max() ?? 60) {
        self.capacity = capacity
    }

    mutating func append(_ value: Double?) {
        values.append(value)
        if values.count > capacity { values.removeFirst(values.count - capacity) }
    }

    mutating func skip(_ readings: Int) {
        for _ in 0..<min(max(readings, 0), capacity) { append(nil) }
    }
}
