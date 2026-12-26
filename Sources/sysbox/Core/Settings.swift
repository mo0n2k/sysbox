import Foundation

protocol KeyValueStore: AnyObject {
    func object(forKey key: String) -> Any?
    func set(_ value: Any?, forKey key: String)
}

extension UserDefaults: KeyValueStore {}

/// Every setting has its own key and is written only when it changes, so keys
/// from newer or older versions stay untouched. A missing or damaged value
/// falls back to its default without affecting the others.
@MainActor
final class Settings {
    private let store: any KeyValueStore

    init(store: any KeyValueStore = UserDefaults.standard) {
        self.store = store
    }

    var isLocked: Bool {
        get { bool("panel.locked", default: false) }
        set { store.set(newValue, forKey: "panel.locked") }
    }

    var floatsOnTop: Bool {
        get { bool("panel.floatOnTop", default: false) }
        set { store.set(newValue, forKey: "panel.floatOnTop") }
    }

    static let refreshChoices = [1, 2, 5, 10]

    /// Seconds between readings.
    var refreshSeconds: Int {
        get {
            let saved = store.object(forKey: "refresh.seconds") as? Int
            return saved.flatMap { Self.refreshChoices.contains($0) ? $0 : nil } ?? 2
        }
        set { store.set(newValue, forKey: "refresh.seconds") }
    }

    var isAnimated: Bool {
        get { bool("theme.animated", default: false) }
        set { store.set(newValue, forKey: "theme.animated") }
    }

    var snapsToEdges: Bool {
        get { bool("panel.snapToEdges", default: false) }
        set { store.set(newValue, forKey: "panel.snapToEdges") }
    }

    /// Where the panel is snapped. `nil` until it has snapped somewhere.
    var snapSpot: SnapSpot? {
        get { (store.object(forKey: "panel.snapSpot") as? String).flatMap(SnapSpot.init) }
        set { store.set(newValue?.rawValue, forKey: "panel.snapSpot") }
    }

    /// Top-left corner, so the panel grows downward when modules are added.
    var panelTopLeft: CGPoint? {
        get { point("panel.topLeft") }
        set {
            store.set(newValue.map { [Double($0.x), Double($0.y)] }, forKey: "panel.topLeft")
        }
    }

    func isEnabled(_ module: any StatModule) -> Bool {
        bool("module.\(module.id).enabled", default: module.enabledByDefault)
    }

    func setEnabled(_ enabled: Bool, for module: any StatModule) {
        store.set(enabled, forKey: "module.\(module.id).enabled")
    }

    // MARK: Layout

    /// The name carries the format's version. A new format gets a new key and
    /// reads this one once, so older versions of sysbox keep working.
    private static let layoutKey = "panel.layout.v1"

    /// Modules, elements and display choices. Anything unknown or damaged is left
    /// out, and anything new since the layout was saved goes to its usual place.
    func setup(for modules: [any StatModule]) -> PanelSetup {
        let saved = store.object(forKey: Self.layoutKey) as? [String: Any]
        let shown = saved?["shown"] as? [String: Any]
        let hidden = saved?["hidden"] as? [String: Any]
        let ids = modules.map(\.id)
        var order = (saved?["order"] as? [Any] ?? []).compactMap { $0 as? String }.cleaned(allowed: ids)
        order.insertMissing(ids, order: ids)
        return PanelSetup(
            modules: order.compactMap { id in
                guard let module = modules.first(where: { $0.id == id }) else { return nil }
                var entry = PanelSetup.Module(module, isOn: isEnabled(module))
                func list(_ value: Any?) -> [String] {
                    (value as? [Any] ?? []).compactMap { $0 as? String }.cleaned(allowed: entry.all)
                }
                var elements = list(shown?[id])
                if !elements.isEmpty {
                    let removed = list(hidden?[id])
                    elements.insertMissing(entry.defaults.filter { !removed.contains($0) }, order: entry.all)
                    entry.shown = elements
                }
                return entry
            },
            display: display,
            theme: theme,
            arrangement: arrangement,
            refreshSeconds: refreshSeconds,
            isAnimated: isAnimated
        )
    }

    /// Saves the order and elements. Whether modules are on is saved by `setEnabled`.
    func saveLayout(_ setup: PanelSetup) {
        var shown: [String: [String]] = [:]
        var hidden: [String: [String]] = [:]
        for module in setup.modules where module.shown != module.defaults {
            shown[module.id] = module.shown
            hidden[module.id] = module.defaults.filter { !module.shown.contains($0) }
        }
        store.set(["order": setup.modules.map(\.id), "shown": shown, "hidden": hidden] as [String: Any], forKey: Self.layoutKey)
    }

    var arrangement: PanelSetup.Arrangement {
        get {
            var arrangement = PanelSetup.Arrangement()
            if let columns = store.object(forKey: "panel.columns") as? Int,
               PanelSetup.Arrangement.columnChoices.contains(columns) { arrangement.columns = columns }
            arrangement.isSeparate = bool("panel.separate", default: false)
            return arrangement
        }
        set {
            store.set(newValue.columns, forKey: "panel.columns")
            store.set(newValue.isSeparate, forKey: "panel.separate")
        }
    }

    /// Where a module's own panel is.
    func topLeft(of module: String) -> CGPoint? { point("module.\(module).topLeft") }

    /// How large the panel was when it was put there.
    func placedSize(of module: String) -> CGSize? {
        point("module.\(module).placedSize").flatMap { $0.x > 0 && $0.y > 0 ? CGSize(width: $0.x, height: $0.y) : nil }
    }

    /// Where the user put a separate panel.
    func setPlace(_ frame: CGRect, of module: String) {
        store.set([Double(frame.minX), Double(frame.maxY)], forKey: "module.\(module).topLeft")
        store.set([Double(frame.width), Double(frame.height)], forKey: "module.\(module).placedSize")
    }

    /// Separate panels that the user put closer together than the usual gap. `nil` before 1.1.1.
    var panelOverlaps: Set<PanelLayout.Pair>? {
        get {
            (store.object(forKey: "panel.overlaps") as? [[String]]).map { pairs in
                Set(pairs.filter { $0.count == 2 }.map { PanelLayout.Pair($0[0], $0[1]) })
            }
        }
        set {
            store.set(newValue.map { $0.map { [$0.first, $0.second] }.sorted { $0.joined(separator: " ") < $1.joined(separator: " ") } }, forKey: "panel.overlaps")
        }
    }

    /// As with the layout, the names carry the format's version.
    var theme: Theme {
        get { (store.object(forKey: "theme.v1") as? [String: Any]).map(Theme.init(dictionary:)) ?? Theme() }
        set { store.set(newValue.dictionary, forKey: "theme.v1") }
    }

    var savedThemes: [NamedTheme] {
        get {
            (store.object(forKey: "themes.saved.v1") as? [Any] ?? []).compactMap { value in
                guard let values = value as? [String: Any],
                      let name = (values["name"] as? String).flatMap(NamedTheme.cleanName) else { return nil }
                return NamedTheme(name: name, theme: Theme(dictionary: values), animation: values["animate"] as? Bool)
            }
        }
        set {
            store.set(newValue.map { $0.dictionary }, forKey: "themes.saved.v1")
        }
    }

    var display: DisplayOptions {
        get {
            var options = DisplayOptions()
            if let unit = (store.object(forKey: "units.temperature") as? String).flatMap(TemperatureUnit.init) {
                options.temperature = unit
            }
            if let unit = (store.object(forKey: "units.speed") as? String).flatMap(SpeedUnit.init) {
                options.speed = unit
            }
            if let readings = store.object(forKey: "graph.readings") as? Int, DisplayOptions.graphChoices.contains(readings) {
                options.graphReadings = readings
            }
            return options
        }
        set {
            let old = display
            if newValue.temperature != old.temperature { store.set(newValue.temperature.rawValue, forKey: "units.temperature") }
            if newValue.speed != old.speed { store.set(newValue.speed.rawValue, forKey: "units.speed") }
            if newValue.graphReadings != old.graphReadings { store.set(newValue.graphReadings, forKey: "graph.readings") }
        }
    }

    private func point(_ key: String) -> CGPoint? {
        guard let xy = store.object(forKey: key) as? [Double],
              xy.count == 2, xy.allSatisfy(\.isFinite) else { return nil }
        return CGPoint(x: xy[0], y: xy[1])
    }

    private func bool(_ key: String, default fallback: Bool) -> Bool {
        store.object(forKey: key) as? Bool ?? fallback
    }
}
