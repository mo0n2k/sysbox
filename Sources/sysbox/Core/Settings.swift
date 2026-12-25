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
        get {
            guard let xy = store.object(forKey: "panel.topLeft") as? [Double],
                  xy.count == 2, xy.allSatisfy(\.isFinite) else { return nil }
            return CGPoint(x: xy[0], y: xy[1])
        }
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

    private func bool(_ key: String, default fallback: Bool) -> Bool {
        store.object(forKey: key) as? Bool ?? fallback
    }
}
