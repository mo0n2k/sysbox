import SwiftUI

struct CustomizeView: View {
    nonisolated static let space = "customize"
    let customizer: Customizer

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                Picker("section", selection: Binding { customizer.section } set: { customizer.section = $0 }) {
                    ForEach(Customizer.Section.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding(12)
                Divider()
                switch customizer.section {
                case .parts:
                    PartsList(customizer: customizer)
                    Divider()
                    DisplayChoices(customizer: customizer).padding(16)
                case .look:
                    LookChoices(customizer: customizer)
                case .layout:
                    LayoutChoices(customizer: customizer)
                }
            }
            .frame(width: 300)
            Divider()
            VStack(spacing: 0) {
                Toolbar(customizer: customizer).padding(12)
                Divider()
                Preview(customizer: customizer)
            }
        }
        .background(Color(white: 0.11))
        .overlay { DragOverlay(customizer: customizer) }
        .coordinateSpace(.named(Self.space))
        .tint(Theme.standard.accent)
    }
}

/// Every module and element there is. Click or drag to add.
private struct PartsList: View {
    let customizer: Customizer

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Drag parts onto the panel, or click to add and remove them.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                ForEach(customizer.modules, id: \.id) { module in
                    let part = PanelPart(module: module.id)
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle(isOn: shown(part)) {
                            Text(module.title)
                                .font(Theme.standard.headerFont)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .overlay(surface(part))
                        }
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        FlowLayout(spacing: 6) {
                            ForEach(module.elements) { element in
                                let part = PanelPart(module: module.id, element: element.id)
                                Toggle(element.title, isOn: shown(part))
                                    .toggleStyle(ChipStyle())
                                    .overlay(surface(part))
                                    .accessibilityLabel(customizer.title(of: part))
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private func shown(_ part: PanelPart) -> Binding<Bool> {
        Binding {
            customizer.isShown(part)
        } set: { shown in
            customizer.setShown(part, shown)
        }
    }

    private func surface(_ part: PanelPart) -> some View {
        DragSurface(customizer: customizer, isPanel: false) { _ in part } click: { _ in
            customizer.setShown(part, !customizer.isShown(part))
        }
    }
}

private struct ChipStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: configuration.isOn ? "checkmark" : "plus").font(.system(size: 8, weight: .bold))
                configuration.label
            }
            .font(Theme.standard.font)
            .padding(.horizontal, 8)
            .frame(height: 20)
            .foregroundStyle(configuration.isOn ? Theme.standard.accent : Theme.standard.dimText)
            .background(Capsule().fill(configuration.isOn ? Theme.standard.accent.opacity(0.16) : .white.opacity(0.06)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}

private struct DisplayChoices: View {
    let customizer: Customizer

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
            row("temperature", choice(\.display.temperature), TemperatureUnit.allCases) { $0.symbol }
            row("speeds in", choice(\.display.speed), SpeedUnit.allCases) { $0.rawValue }
            row("refresh every", choice(\.refreshSeconds), Settings.refreshChoices) { $0 == 1 ? "1 second" : "\($0) seconds" }
            row("graphs show", choice(\.display.graphReadings), DisplayOptions.graphChoices) {
                DisplayOptions.graphLength(readings: $0, refreshSeconds: customizer.setup.refreshSeconds)
            }
        }
        .font(Theme.standard.font)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func choice<Value>(_ path: WritableKeyPath<PanelSetup, Value>) -> Binding<Value> {
        Binding { customizer.setup[keyPath: path] } set: { value in customizer.change { $0[keyPath: path] = value } }
    }

    private func row<Value: Hashable>(
        _ title: String, _ value: Binding<Value>, _ choices: [Value], label: @escaping (Value) -> String
    ) -> some View {
        GridRow {
            Text(title).foregroundStyle(.secondary)
            Picker(title, selection: value) {
                ForEach(choices, id: \.self) { Text(label($0)) }
            }
            .labelsHidden()
        }
    }
}

private struct Toolbar: View {
    let customizer: Customizer

    var body: some View {
        HStack(spacing: 8) {
            button("undo (⌘Z)", "arrow.uturn.backward", customizer.canUndo) { customizer.undo() }
            button("redo (⇧⌘Z)", "arrow.uturn.forward", customizer.canRedo) { customizer.redo() }
            Divider().frame(height: 16)
            button("move up (⌘↑)", "arrow.up", canMove(-1)) { customizer.moveSelection(by: -1) }
            button("move down (⌘↓)", "arrow.down", canMove(1)) { customizer.moveSelection(by: 1) }
            button("remove (delete)", "minus.circle", customizer.selection != nil) { customizer.removeSelection() }
            Text(customizer.selection.map(customizer.title) ?? "changes show on your desktop right away")
                .font(Theme.standard.font)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            Button("reset…") { customizer.isConfirmingReset = true }
        }
        .confirmationDialog(
            "Reset the panel to how it came?",
            isPresented: Binding { customizer.isConfirmingReset } set: { customizer.isConfirmingReset = $0 }
        ) {
            Button("Reset", role: .destructive) { customizer.reset() }
        } message: {
            Text("This resets the stats, their order, the look and layout, units, refresh rate and graph length. Saved themes stay. You can undo it while sysbox is running.")
        }
    }

    private func canMove(_ step: Int) -> Bool {
        customizer.selection.map { customizer.canMove($0, by: step) } ?? false
    }

    private func button(_ title: String, _ symbol: String, _ isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).frame(width: 14) }
            .disabled(!isOn)
            .help(title)
            .accessibilityLabel(title)
    }
}

/// The live panel, shrunk when the window is too small for it.
private struct Preview: View {
    let customizer: Customizer

    var body: some View {
        GeometryReader { proxy in
            let size = customizer.columns.isEmpty ? CGSize(width: 250, height: 160) : customizer.panelSize
            let scale = min(1, (proxy.size.width - 48) / size.width, (proxy.size.height - 48) / size.height)
            Group {
                if customizer.columns.isEmpty {
                    RoundedRectangle(cornerRadius: Theme.standard.cornerRadius)
                        .strokeBorder(Theme.standard.accent.opacity(customizer.drag?.slot == nil ? 0.3 : 1), style: StrokeStyle(dash: [6]))
                        .overlay(Text("drag something here").font(Theme.standard.font).foregroundStyle(Theme.standard.dimText))
                        .frame(width: size.width, height: size.height)
                } else {
                    PanelView(
                        columns: customizer.columns, display: customizer.setup.display, theme: customizer.setup.theme,
                        isSeparate: customizer.setup.arrangement.isSeparate, customizer: customizer,
                        motion: customizer.setup.isAnimated ? customizer.motion : nil
                    )
                }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(CustomizeView.space)) } action: { frame in
                customizer.panelFrame = frame
            }
            .scaleEffect(max(scale, 0.1))
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .background(LinearGradient(
            colors: [Color(red: 0.24, green: 0.31, blue: 0.40), Color(red: 0.13, green: 0.16, blue: 0.22)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        ))
        .clipped()
        .overlay {
            DragSurface(customizer: customizer, isPanel: true, part: customizer.part(at:)) { customizer.selection = $0 }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("panel preview")
    }
}

/// The insertion line, and a label that follows the pointer.
private struct DragOverlay: View {
    let customizer: Customizer

    var body: some View {
        if let drag = customizer.drag {
            let isRemoving = drag.slot == nil && drag.isFromPanel
            ZStack(alignment: .topLeading) {
                if let line = drag.slot?.line, line.width > 0 {
                    Capsule()
                        .fill(Theme.standard.accent)
                        .frame(width: line.width, height: 3)
                        .offset(x: line.minX, y: line.midY - 1.5)
                }
                Label(
                    isRemoving ? "remove \(customizer.title(of: drag.part))" : customizer.title(of: drag.part),
                    systemImage: isRemoving ? "minus.circle.fill" : "plus.circle.fill"
                )
                .font(Theme.standard.font)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .foregroundStyle(isRemoving ? Color.red : Theme.standard.accent)
                .background(Capsule().fill(Color(white: 0.08)).stroke(Theme.standard.borderColor))
                .fixedSize()
                .offset(x: drag.location.x + 12, y: drag.location.y + 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// Places items next to each other and wraps like text.
private struct FlowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let points = points(width: width, subviews)
        let height = zip(points, subviews).map { $0.y + $1.sizeThatFits(.unspecified).height }.max() ?? 0
        return CGSize(width: width.isFinite ? width : 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (point, view) in zip(points(width: bounds.width, subviews), subviews) {
            view.place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .unspecified)
        }
    }

    private func points(width: CGFloat, _ subviews: Subviews) -> [CGPoint] {
        var x: CGFloat = 0
        var y: CGFloat = 0
        return subviews.map { view in
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += size.height + spacing
            }
            defer { x += size.width + spacing }
            return CGPoint(x: x, y: y)
        }
    }
}
