import SwiftUI

/// A ready-made choice of elements and columns. It keeps which modules are on, and their order.
struct LayoutPreset: Identifiable, Sendable {
    let id: String
    let symbol: String
    let apply: @Sendable (inout PanelSetup) -> Void

    static let all = [
        LayoutPreset(id: "everything", symbol: "list.bullet.rectangle") { setup in
            setElements(in: &setup) { $0.defaults }
            setup.arrangement.columns = 0
        },
        LayoutPreset(id: "compact", symbol: "rectangle.compress.vertical") { setup in
            setElements(in: &setup) { compact[$0.id] ?? $0.defaults }
            setup.arrangement.columns = 0
        },
        LayoutPreset(id: "graphs", symbol: "waveform.path.ecg.rectangle") { setup in
            setElements(in: &setup) { module in
                module.all.contains("graph")
                    ? module.defaults.filter { ["number", "title", "graph"].contains($0) }
                    : compact[module.id] ?? module.defaults
            }
            setup.arrangement.columns = 0
        },
        LayoutPreset(id: "wide", symbol: "rectangle.split.3x1") { setup in
            setElements(in: &setup) { compact[$0.id] ?? $0.defaults }
            setup.arrangement = PanelSetup.Arrangement(columns: PanelSetup.Arrangement.columnPerModule)
        },
    ]

    static let compact = [
        "cpu": ["number", "bar"], "gpu": ["number", "bar"], "ram": ["number", "bar"],
        "temperature": ["title", "chipPair"], "battery": ["number", "bar"], "devices": ["title", "devices"],
        "network": ["title", "speedPair"],
        "storage": ["number", "bar"], "power": ["title", "wholeMac"], "system": ["title", "time", "uptime"],
        "processes": ["title", "cpu"],
    ]

    private static func setElements(in setup: inout PanelSetup, _ choose: (PanelSetup.Module) -> [String]) {
        for index in setup.modules.indices { setup.modules[index].shown = choose(setup.modules[index]) }
    }
}

struct LayoutChoices: View {
    let customizer: Customizer

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("ready-made").font(Theme.standard.headerFont)
                    LazyVGrid(columns: [GridItem(spacing: 8), GridItem(spacing: 8)], spacing: 8) {
                        ForEach(LayoutPreset.all) { preset in
                            Button { customizer.change(preset.apply) } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: preset.symbol).font(.system(size: 18)).foregroundStyle(Theme.standard.accent)
                                    Text(preset.id)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 60)
                                .background(RoundedRectangle(cornerRadius: 8).fill(.white.opacity(0.06)))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(preset.id) layout")
                        }
                    }
                    note("These change which parts show. Your stats and their order stay.")
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("panels").font(Theme.standard.headerFont)
                    Picker("panels", selection: arrangement(\.isSeparate)) {
                        Text("one panel").tag(false)
                        Text("separate").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    if customizer.setup.arrangement.isSeparate {
                        note("Every stat has its own panel. Drag them where you like on the desktop. With “snap to edges” on, they line up with each other.")
                    } else {
                        Picker("columns", selection: arrangement(\.columns)) {
                            ForEach(PanelSetup.Arrangement.columnChoices, id: \.self) { Text(Self.title($0)) }
                        }
                        note("There may be fewer columns if your screen isn't wide enough, and more if it isn't tall enough.")
                    }
                }
            }
            .font(Theme.standard.font)
            .padding(16)
        }
    }

    private static func title(_ columns: Int) -> String {
        switch columns {
        case 0: "automatic"
        case PanelSetup.Arrangement.columnPerModule: "one for each stat"
        default: "\(columns)"
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func arrangement<Value>(_ path: WritableKeyPath<PanelSetup.Arrangement, Value>) -> Binding<Value> {
        Binding { customizer.setup.arrangement[keyPath: path] } set: { value in
            customizer.change { $0.arrangement[keyPath: path] = value }
        }
    }
}
