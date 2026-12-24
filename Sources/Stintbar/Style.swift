import SwiftUI

enum Style {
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
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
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
            .frame(height: 4)
        }
    }
}
