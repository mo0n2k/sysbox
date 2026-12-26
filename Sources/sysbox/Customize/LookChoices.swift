import SwiftUI

struct LookChoices: View {
    let customizer: Customizer

    private var theme: Theme { customizer.setup.theme }

    var body: some View {
        ScrollView { choices }
    }

    /// Must fit the column's width.
    var choices: some View {
        VStack(alignment: .leading, spacing: 20) {
            ThemeList(customizer: customizer)
            section("motion") {
                Toggle("animate", isOn: Binding { customizer.setup.isAnimated } set: { new in customizer.change { $0.isAnimated = new } })
                if customizer.setup.isAnimated {
                    choice("what moves", value(\.motion), Theme.Motion.allCases.filter { theme.allows($0) || $0 == theme.motion }, isMenu: true, name: Self.name)
                    Text(theme.activeMotion == .still
                        ? "This look stays still. Pick what moves, or another theme."
                        : "Uses some more power. It stops while covered, in Low Power Mode and with Reduce Motion.")
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            section("background") {
                Picker("background", selection: value(\.background)) {
                    ForEach(Theme.Background.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .controlSize(.small)
                .labelsHidden()
                slider("strength", \.opacity, Theme.Limits.opacity)
                    .disabled(theme.background == .solid || theme.background == .none)
                color("color", \.backgroundColor).disabled(theme.background == .none)
                Toggle("aurora", isOn: Binding { theme.backdrop == .aurora } set: { new in
                    customizer.change { $0.theme.backdrop = new ? .aurora : .none }
                })
                .disabled(theme.background == .none)
            }
            section("outline") {
                choice("corners", Binding { theme.cornerRadius == 0 ? "sharp" : theme.corners.rawValue } set: { new in
                    customizer.change {
                        $0.theme.corners = Theme.Corners(rawValue: new) ?? .rounded
                        if (new == "sharp") != ($0.theme.cornerRadius == 0) {
                            $0.theme.cornerRadius = new == "sharp" ? 0 : Theme.standard.cornerRadius
                        }
                    }
                }, ["sharp"] + Theme.Corners.allCases.map(\.rawValue), isMenu: true) { $0 }
                if theme.cornerRadius > 0 { slider(theme.corners == .pixel ? "step size" : "roundness", \.cornerRadius, 1...Theme.Limits.cornerRadius.upperBound) }
                slider("strength", \.border, Theme.Limits.border, undoName: "border")
                if theme.border > 0 {
                    slider("thickness", \.borderWidth, Theme.Limits.borderWidth)
                    ownColor("own outline color", "line color", \.outlineColor, theme.textColor)
                    choice("line", value(\.isDashed), [false, true]) { $0 ? "dashed" : "solid" }
                    Toggle("gap at the top", isOn: value(\.hasGap))
                }
                if theme.showsGap {
                    choice("place", value(\.gapPlace), Theme.GapPlace.allCases, isMenu: true) { $0.rawValue }
                    slider("gap size", \.gapSize, Theme.Limits.gapSize)
                    Toggle("name in the gap", isOn: value(\.hasTitle))
                }
                slider("glow", \.glow, Theme.Limits.glow)
                Toggle("torn bottom edge", isOn: value(\.isTorn))
                Toggle("hard shadow", isOn: value(\.hasShadow)).disabled(theme.background == .none)
            }
            section("bars and graphs") {
                choice("bars", value(\.bars), Theme.Bars.allCases, isMenu: true) { $0.rawValue }
                slider("bar size", \.barSize, Theme.Limits.barSize)
                Toggle("red above 80%", isOn: value(\.hasRedZone))
                choice("graphs", value(\.graph), Theme.Graph.allCases, isMenu: true) { $0.rawValue }
                ownColor("own bar color", "bar color", \.barColor, theme.accentColor)
            }
            section("rows") {
                Toggle("dots between name and value", isOn: value(\.hasLeaders))
                choice("divider", value(\.separator), Theme.Separator.allCases, isMenu: true) { $0.rawValue }
            }
            section("text") {
                Picker("font", selection: value(\.typeface)) {
                    ForEach(Theme.Typeface.allCases, id: \.self) { Text($0.rawValue) }
                }
                color("text color", \.textColor)
                color("accent color", \.accentColor)
                if !theme.isReadable {
                    Label("This text may be hard to read on this background.", systemImage: "exclamationmark.triangle")
                        .font(.callout)
                        .foregroundStyle(.orange)
                }
                slider("size", \.textSize, Theme.Limits.textSize)
            }
            section("room") {
                slider("spacing", \.spacing, Theme.Limits.spacing)
                slider("width", \.width, Theme.Limits.width)
            }
        }
        .font(Theme.standard.font)
        .padding(16)
    }

    private static func name(_ motion: Theme.Motion) -> String {
        switch motion {
        case .automatic: "fits the look"
        case .still: "nothing"
        case .glow: "glow breathes"
        case .gap: "gap travels"
        case .cursor: "cursor blinks"
        case .sweep: "bars sweep"
        case .drift: "aurora drifts"
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(Theme.standard.headerFont)
            content()
        }
    }

    private func value<Value>(_ path: WritableKeyPath<Theme, Value>) -> Binding<Value> {
        Binding { theme[keyPath: path] } set: { value in
            customizer.change { $0.theme[keyPath: path] = value }
        }
    }

    /// Dragging a slider or picking a color is one step to undo.
    private func smoothValue<Value>(_ title: String, _ path: WritableKeyPath<Theme, Value>) -> Binding<Value> {
        Binding { theme[keyPath: path] } set: { value in
            customizer.change(joining: title) { $0.theme[keyPath: path] = value }
        }
    }

    private func slider(_ title: String, _ path: WritableKeyPath<Theme, Double>, _ range: ClosedRange<Double>, undoName: String? = nil) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary).frame(width: 84, alignment: .leading)
            Slider(value: smoothValue(undoName ?? title, path), in: range).controlSize(.small).accessibilityLabel(title)
        }
    }

    private func choice<Value: Hashable>(_ title: String, _ value: Binding<Value>, _ values: [Value], isMenu: Bool = false, name: @escaping (Value) -> String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary).frame(width: 84, alignment: .leading)
            let picker = Picker(title, selection: value) {
                ForEach(values, id: \.self) { Text(name($0)) }
            }
            .labelsHidden()
            if isMenu { picker.pickerStyle(.menu) } else { picker.pickerStyle(.segmented) }
        }
    }

    @ViewBuilder
    private func ownColor(_ name: String, _ title: String, _ path: WritableKeyPath<Theme, ThemeColor?>, _ usual: ThemeColor) -> some View {
        Toggle(name, isOn: Binding { theme[keyPath: path] != nil } set: { isOn in
            customizer.change { $0.theme[keyPath: path] = isOn ? usual : nil }
        })
        if theme[keyPath: path] != nil {
            color(title, Binding { theme[keyPath: path] ?? usual } set: { new in
                customizer.change(joining: title) { $0.theme[keyPath: path] = new }
            })
        }
    }

    private func color(_ title: String, _ path: WritableKeyPath<Theme, ThemeColor>) -> some View {
        color(title, smoothValue(title, path))
    }

    private func color(_ title: String, _ color: Binding<ThemeColor>) -> some View {
        ColorPicker(selection: Binding { color.wrappedValue.color } set: { new in
            if let new = ThemeColor(NSColor(new)) { color.wrappedValue = new }
        }, supportsOpacity: false) {
            Text(title).foregroundStyle(.secondary).frame(width: 84, alignment: .leading)
        }
    }
}

private struct ThemeList: View {
    let customizer: Customizer

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("themes").font(Theme.standard.headerFont)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(NamedTheme.builtIn) { swatch($0) }
                ForEach(customizer.savedThemes) { theme in
                    swatch(theme).contextMenu {
                        Button("delete \(theme.name)") { customizer.deleteTheme(theme.name) }
                    }
                }
            }
            HStack {
                TextField("name", text: Binding { customizer.themeName } set: { customizer.themeName = $0 })
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { customizer.saveTheme() }
                Button("save") { customizer.saveTheme() }
                    .disabled(NamedTheme.cleanName(customizer.themeName) == nil)
            }
            HStack {
                Button("import…") { customizer.importTheme() }
                Button("export…") { customizer.exportTheme() }
                Spacer()
            }
            if let message = customizer.themeMessage {
                Text(message).font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private func swatch(_ named: NamedTheme) -> some View {
        let theme = named.theme
        let isCurrent = customizer.setup.theme == theme
        var small = theme
        small.cornerRadius = min(theme.cornerRadius, 14)
        return Button { customizer.pick(theme) } label: {
            VStack(spacing: 5) {
                Text(named.name)
                    .font(Font(FontCache.font(theme.typeface, size: 11)))
                    .foregroundStyle(theme.accent)
                    .lineLimit(1)
                if theme.bars == .smooth {
                    Capsule().fill(theme.barColor?.color ?? theme.text).frame(width: 34, height: 2)
                } else {
                    HStack(spacing: 2) {
                        ForEach(0..<(theme.bars == .blocks ? 5 : 8), id: \.self) { _ in theme.drawing }
                    }
                    .frame(width: 34, height: 5)
                }
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background {
                PanelShape(theme: small)
                    .fill(theme.backgroundColor.color.opacity(theme.background == .none ? 0 : theme.background == .frosted ? 0.7 : 1))
                    .strokeBorder(isCurrent ? Theme.standard.accent : (theme.outlineColor ?? theme.textColor).color.opacity(max(theme.border, 0.15)), lineWidth: isCurrent ? 2 : 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(named.name) theme")
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
