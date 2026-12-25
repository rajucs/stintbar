import SwiftUI

enum Style {
    /// The logo's colours: a flame that goes from yellow to red as the budget is used.
    /// Light mode gets darker shades, or the yellow could not be read.
    static let fresh = flame(light: 0xA86B00, dark: 0xFFC43D)
    static let low = flame(light: 0xD2560A, dark: 0xFF8A24)
    static let over = flame(light: 0xD32F3A, dark: 0xFF4D57)

    private static func flame(light: UInt32, dark: UInt32) -> NSColor {
        NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: 1)
        }
    }

    private static let palette: [Color] = [.blue, .purple, .pink, .orange, .teal, .indigo, .mint, .brown, .cyan]

    /// The same project always gets the same colour.
    static func color(_ project: String) -> Color {
        let sum = project.lowercased().unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 100_003 }
        return palette[sum % palette.count]
    }
}

struct Card<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title.uppercased()).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            content
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.07)))
    }
}

/// Name, a bar and the time: used for today's projects and the month's.
struct ProjectBar: View {
    let name: String
    let value: String
    /// 0…1
    let fraction: Double
    var color: Color?

    var body: some View {
        VStack(spacing: 3) {
            HStack {
                Circle().fill(Style.color(name)).frame(width: 8, height: 8)
                Text(name).lineLimit(1).truncationMode(.middle)
                Spacer()
                Text(value).monospacedDigit().foregroundStyle(.secondary).fixedSize()
            }
            .font(.callout)
            GeometryReader { space in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.1))
                    Capsule().fill(color ?? Style.color(name))
                        .frame(width: space.size.width * min(1, max(0, fraction)))
                }
            }
            .frame(height: 5)
        }
    }
}

/// The flame as a fill: for the main button, the bars and the ring.
extension Style {
    static let flameGradient = LinearGradient(
        colors: [Color(red: 1, green: 0.77, blue: 0.24), Color(red: 1, green: 0.48, blue: 0.15)],
        startPoint: .top, endPoint: .bottom)
}

/// Rounded buttons that light up under the pointer and give way when pressed.
struct SoftButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, prominent: prominent)
    }

    private struct Face: View {
        let configuration: Configuration
        let prominent: Bool
        @Environment(\.isEnabled) private var enabled
        @Environment(\.controlSize) private var size
        @State private var hovering = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: size == .large ? 11 : 8, style: .continuous)
            configuration.label
                .font(size == .large ? .body.weight(.semibold) : .callout.weight(.medium))
                .foregroundStyle(prominent ? Color.black.opacity(0.82) : Color.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, size == .large ? 8 : 4)
                .background {
                    if prominent {
                        shape.fill(Style.flameGradient).brightness(hovering ? 0.05 : 0)
                    } else {
                        shape.fill(Color.primary.opacity(hovering && enabled ? 0.15 : 0.09))
                    }
                }
                .contentShape(shape)
                .opacity(enabled ? 1 : 0.4)
                .scaleEffect(configuration.isPressed ? 0.96 : 1)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.15), value: hovering)
                .onHover { hovering = $0 }
        }
    }
}

extension View {
    /// A text field in the same soft shape as the buttons.
    func softField() -> some View {
        textFieldStyle(.plain)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}
