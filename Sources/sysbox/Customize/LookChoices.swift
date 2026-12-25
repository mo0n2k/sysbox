import SwiftUI

struct LookChoices: View {
    let customizer: Customizer

    private var theme: Theme { customizer.setup.theme }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ThemeList(customizer: customizer)
                section("background") {
                    Picker("background", selection: value(\.background)) {
                        ForEach(Theme.Background.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    slider("strength", \.opacity, Theme.Limits.opacity)
                        .disabled(theme.background == .solid || theme.background == .none)
                    color("color", \.backgroundColor).disabled(theme.background == .none)
                }
                section("outline") {
                    choice("corners", Binding { theme.cornerRadius == 0 ? "sharp" : "rounded" } set: { new in
                        guard (new == "sharp") != (theme.cornerRadius == 0) else { return }
                        customizer.change { $0.theme.cornerRadius = new == "sharp" ? 0 : Theme.standard.cornerRadius }
                    }, ["sharp", "rounded"]) { $0 }
                    if theme.cornerRadius > 0 { slider("roundness", \.cornerRadius, 1...Theme.Limits.cornerRadius.upperBound) }
                    slider("strength", \.border, Theme.Limits.border, undoName: "border")
                    if theme.border > 0 {
                        slider("thickness", \.borderWidth, Theme.Limits.borderWidth)
                        choice("line", value(\.isDashed), [false, true]) { $0 ? "dashed" : "solid" }
                        Toggle("gap at the top", isOn: value(\.hasGap))
                    }
                    if theme.showsGap {
                        choice("place", value(\.gapPlace), Theme.GapPlace.allCases) { $0.rawValue }
                        slider("gap size", \.gapSize, Theme.Limits.gapSize)
                        Toggle("name in the gap", isOn: value(\.hasTitle))
                    }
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

    private func choice<Value: Hashable>(_ title: String, _ value: Binding<Value>, _ values: [Value], name: @escaping (Value) -> String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary).frame(width: 84, alignment: .leading)
            Picker(title, selection: value) {
                ForEach(values, id: \.self) { Text(name($0)) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    private func color(_ title: String, _ path: WritableKeyPath<Theme, ThemeColor>) -> some View {
        let color = smoothValue(title, path)
        return ColorPicker(selection: Binding { color.wrappedValue.color } set: { new in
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
        return Button { customizer.change { $0.theme = theme } } label: {
            VStack(spacing: 5) {
                Text(named.name)
                    .font(Font(FontCache.font(theme.typeface, size: 11)))
                    .foregroundStyle(theme.accent)
                    .lineLimit(1)
                Capsule().fill(theme.text).frame(width: 34, height: 2)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background {
                RoundedRectangle(cornerRadius: min(theme.cornerRadius, 14))
                    .fill(theme.backgroundColor.color.opacity(theme.background == .none ? 0 : theme.background == .frosted ? 0.7 : 1))
                    .strokeBorder(isCurrent ? Theme.standard.accent : theme.textColor.color.opacity(max(theme.border, 0.15)), lineWidth: isCurrent ? 2 : 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(named.name) theme")
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
