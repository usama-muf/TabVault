import SwiftUI

enum Theme {
    static let panelColor = nsColor(0xFFFFFF, 0x232428)
    static let panel = Color(panelColor)
    static let text = color(0x1B1D21, 0xF1F2F4)
    static let secondary = color(0x5B616B, 0xA9AFBA)
    static let grip = color(0x7A808B, 0x8B919C)
    static let divider = color(0xE3E5E9, 0x37393F)
    static let border = color(0xC9CDD4, 0x4A4D55)
    static let fill = color(0xF1F3F6, 0x303238)
    static let accentFill = color(0x0A5FD7, 0x0A5FD7)
    static let accentText = color(0x0A5FD6, 0x8AB8FF)
    static let accentTint = color(0xE6EFFC, 0x20344F)
    static let dangerFill = color(0xC0281E, 0xC0281E)

    private static func color(_ light: Int, _ dark: Int) -> Color {
        Color(nsColor(light, dark))
    }

    private static func nsColor(_ light: Int, _ dark: Int) -> NSColor {
        NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
    }
}

struct PillButtonStyle: ButtonStyle {
    enum Kind { case plain, accent, danger }
    var kind: Kind = .plain
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 10)
            .frame(height: 28)
            .foregroundColor(kind == .plain ? Theme.text : .white)
            .background(background)
            .cornerRadius(6)
            .opacity(!isEnabled ? 0.5 : configuration.isPressed ? 0.75 : 1)
            .contentShape(Rectangle())
    }

    private var background: Color {
        switch kind {
        case .plain: return Theme.fill
        case .accent: return Theme.accentFill
        case .danger: return Theme.dangerFill
        }
    }
}

struct IconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(Theme.secondary)
            .frame(width: 28, height: 28)
            .background(configuration.isPressed ? Theme.fill : Color.clear)
            .cornerRadius(6)
            .contentShape(Rectangle())
    }
}

/// The three-dot button. `label` tells VoiceOver what the menu is for.
struct MoreMenu<Content: View>: View {
    let label: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        Menu(content: content) {
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .foregroundColor(Theme.secondary)
        .frame(width: 28, height: 28)
        .accessibilityLabel(label)
        .help(label)
    }
}

extension View {
    func fieldStyle(border: Color = Theme.border) -> some View {
        textFieldStyle(.plain)
            .font(.system(size: 13))
            .foregroundColor(Theme.text)
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(Theme.panel)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(border))
            .cornerRadius(6)
    }
}
