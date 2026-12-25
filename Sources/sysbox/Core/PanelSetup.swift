/// Everything the customize window can change.
struct PanelSetup: Equatable {
    struct Module: Equatable, Identifiable {
        let id: String
        var isOn: Bool
        /// Element ids from top to bottom. Never empty for a module that has elements.
        var shown: [String]
        let defaults: [String]
    }

    /// Every module, in panel order. Modules that are off keep their place and parts.
    var modules: [Module]
    var display = DisplayOptions()
    var refreshSeconds = 2

    var on: [Module] { modules.filter(\.isOn) }

    subscript(id: String) -> Module? { modules.first { $0.id == id } }

    /// Turns the module on and puts it before position `index` of the ones that are on.
    mutating func placeModule(_ id: String, at index: Int) {
        guard let old = modules.firstIndex(where: { $0.id == id }) else { return }
        let visible = on
        let next = index < visible.count ? visible[max(index, 0)].id : nil
        guard next != id else { return }
        var module = modules.remove(at: old)
        module.isOn = true
        if let next, let new = modules.firstIndex(where: { $0.id == next }) {
            modules.insert(module, at: new)
        } else {
            modules.insert(module, at: (modules.lastIndex(where: \.isOn) ?? modules.count - 1) + 1)
        }
    }

    mutating func setModule(_ id: String, on: Bool) {
        guard let index = modules.firstIndex(where: { $0.id == id }) else { return }
        modules[index].isOn = on
    }

    /// Adds or moves an element before position `index` of the ones shown. Without
    /// an index, a new element goes to its usual place.
    mutating func placeElement(_ element: String, in id: String, at index: Int? = nil) {
        guard let position = modules.firstIndex(where: { $0.id == id }),
              modules[position].defaults.contains(element) else { return }
        // A module that is off starts with just this element.
        var shown = modules[position].isOn ? modules[position].shown : []
        modules[position].isOn = true
        let old = shown.firstIndex(of: element)
        if let index {
            var index = min(max(index, 0), shown.count)
            if let old {
                shown.remove(at: old)
                if old < index { index -= 1 }
            }
            shown.insert(element, at: index)
        } else if old == nil {
            shown.insertMissing([element], order: modules[position].defaults)
        }
        modules[position].shown = shown
    }

    /// Removing the last element turns the module off, with all its elements back for next time.
    mutating func removeElement(_ element: String, from id: String) {
        guard let position = modules.firstIndex(where: { $0.id == id }) else { return }
        modules[position].shown.removeAll { $0 == element }
        if modules[position].shown.isEmpty {
            modules[position].isOn = false
            modules[position].shown = modules[position].defaults
        }
    }
}

extension [String] {
    /// Adds each missing item after the item that comes before it in `order`.
    mutating func insertMissing(_ items: [String], order: [String]) {
        for item in items where !contains(item) {
            let before = order.prefix { $0 != item }
            let index = lastIndex { before.contains($0) }.map { $0 + 1 } ?? 0
            insert(item, at: index)
        }
    }

    /// Without repeats and without anything that isn't in `allowed`.
    func cleaned(allowed: [String]) -> [String] {
        var seen: Set<String> = []
        return filter { allowed.contains($0) && seen.insert($0).inserted }
    }
}
