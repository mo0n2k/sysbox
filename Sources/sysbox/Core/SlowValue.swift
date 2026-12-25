/// A value that changes rarely or is costly to read, read again only after `lifetime`.
struct SlowValue<Value> {
    let lifetime: Duration
    private var saved: (value: Value, time: ContinuousClock.Instant)?

    init(lifetime: Duration) { self.lifetime = lifetime }

    mutating func get(at time: ContinuousClock.Instant = .now, read: () -> Value) -> Value {
        if let saved, saved.time.duration(to: time) < lifetime { return saved.value }
        let value = read()
        saved = (value, time)
        return value
    }
}
