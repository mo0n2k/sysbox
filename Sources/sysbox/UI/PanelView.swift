import SwiftUI

struct PanelView: View {
    let monitor: Monitor
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
        VStack(alignment: .leading, spacing: Theme.moduleSpacing) {
            ForEach(monitor.enabledModules, id: \.id) { $0.view }
        }
        .font(Theme.font)
        .foregroundStyle(Theme.text)
        .padding(Theme.padding)
        .frame(width: Theme.panelWidth)
        .background(shape.fill(Theme.background.opacity(reduceTransparency ? 1 : Theme.backgroundOpacity)))
        .overlay(shape.strokeBorder(Theme.border))
        .fixedSize()
    }
}
