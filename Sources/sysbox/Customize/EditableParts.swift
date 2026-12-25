import SwiftUI

extension View {
    func editable(_ block: PanelBlock, _ customizer: Customizer) -> some View {
        let part = PanelPart(module: block.id)
        return accessibilityElement(children: .contain)
            .overlay(alignment: .leading) {
                // Sits in the panel's margin, so the preview stays true to the desktop.
                Capsule()
                    .fill(Theme.standard.accent.opacity(customizer.selection == part ? 0.9 : 0.35))
                    .frame(width: 4)
                    .modifier(Accessible(part: part, title: "\(block.title), whole module", customizer: customizer))
                    .offset(x: -11)
            }
            .modifier(Tracked(part: part, customizer: customizer))
    }

    func editable(_ element: StatElement, in block: PanelBlock, _ customizer: Customizer) -> some View {
        let part = PanelPart(module: block.id, element: element.id)
        return frame(maxWidth: .infinity, alignment: .leading)
            .modifier(Accessible(part: part, title: "\(block.title), \(element.title)", customizer: customizer))
            .modifier(Tracked(part: part, customizer: customizer))
    }
}

/// Remembers where the part is, and shows whether it is selected or being dragged.
private struct Tracked: ViewModifier {
    let part: PanelPart
    let customizer: Customizer

    func body(content: Content) -> some View {
        let isSelected = customizer.selection == part
        content
            .opacity(customizer.drag?.part == part ? 0.3 : 1)
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(Theme.standard.accent, lineWidth: isSelected ? 1 : 0)
                    .padding(-3)
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(CustomizeView.space)) } action: { frame in
                customizer.frames[part] = frame
            }
    }
}

/// Everything the mouse can do, for VoiceOver.
private struct Accessible: ViewModifier {
    let part: PanelPart
    let title: String
    let customizer: Customizer

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityAddTraits(customizer.selection == part ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { customizer.selection = part }
            .accessibilityAction(named: "move up") { customizer.move(part, by: -1) }
            .accessibilityAction(named: "move down") { customizer.move(part, by: 1) }
            .accessibilityAction(named: "remove") { customizer.setShown(part, false) }
    }
}
