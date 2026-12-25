// Sensor names from Stats by exelban (MIT). See THIRD_PARTY.md. Apple doesn't
// document them, and they mean different things on different chips. Checked by
// sysbox on the M4 only.

/// The SMC sensors to average for one chip.
struct TemperatureKeys: Equatable {
    var cpu: [String]
    var gpu: [String]

    /// `chip` is a name like "Apple M4 Pro". `nil` if its sensors aren't known.
    init?(chip: String) {
        let words = chip.split(separator: " ")
        guard words.count >= 2, words[0] == "Apple" else { return nil }
        switch words[1] {
        case "M1":
            cpu = ["Tp09", "Tp0T", "Tp01", "Tp05", "Tp0D", "Tp0H", "Tp0L", "Tp0P", "Tp0X", "Tp0b"]
            gpu = ["Tg05", "Tg0D", "Tg0L", "Tg0T"]
        case "M2":
            cpu = ["Tp1h", "Tp1t", "Tp1p", "Tp1l", "Tp01", "Tp05", "Tp09", "Tp0D", "Tp0X", "Tp0b", "Tp0f", "Tp0j"]
            gpu = ["Tg0f", "Tg0j"]
        case "M3":
            cpu = [
                "Te05", "Te0L", "Te0P", "Te0S", "Tf04", "Tf09", "Tf0A", "Tf0B", "Tf0D", "Tf0E", "Tf44", "Tf49",
                "Tf4A", "Tf4B", "Tf4D", "Tf4E",
            ]
            gpu = [
                "Tf14", "Tf18", "Tf19", "Tf1A", "Tf24", "Tf28", "Tf29", "Tf2A",
            ]
        case "M4":
            cpu = ["Te05", "Te0S", "Te09", "Te0H", "Tp01", "Tp05", "Tp09", "Tp0D", "Tp0V", "Tp0Y", "Tp0b", "Tp0e"]
            gpu = (words.count == 2 ? ["Tg0G", "Tg0H"] : ["Tg1U", "Tg1k"])
                + ["Tg0K", "Tg0L", "Tg0d", "Tg0e", "Tg0j", "Tg0k"]
        case "M5":
            cpu = [
                "Tp00", "Tp04", "Tp08", "Tp0C", "Tp0G", "Tp0K", "Tp0O", "Tp0R", "Tp0U", "Tp0X", "Tp0a", "Tp0d",
                "Tp0g", "Tp0j", "Tp0m", "Tp0p", "Tp0u", "Tp0y",
            ]
            gpu = [
                "Tg0U", "Tg0X", "Tg0d", "Tg0g", "Tg0j", "Tg1Y", "Tg1c", "Tg1g",
            ]
        case "M6":
            cpu = [
                "Tp0j", "Tp0g", "Tp09", "Tp07", "Tp0m", "Tp0L", "Tp0I", "Tp0d", "Tp0E", "Tp0G", "Tp0b", "Tp05",
                "Te07", "Te08", "Te09", "Te0c", "Te0h", "Te0i",
            ]
            gpu = [
                "Tg1e", "Tg0d", "Tg0c", "Tg0b", "Tg1c", "Tg1d", "Tg07", "Tg1f", "Tg09", "Tg0a", "Tg1g", "Tg1h",
            ]
        default:
            return nil
        }
    }
}
