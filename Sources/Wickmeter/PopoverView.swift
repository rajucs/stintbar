import SwiftUI

struct PopoverView: View {
    enum Tab: String, CaseIterable { case today = "Today", stats = "Stats", settings = "Settings" }

    @ObservedObject var model: AppModel
    @ObservedObject private var notifier: Notifier
    @State private var tab: Tab
    @Namespace private var pill

    init(model: AppModel, tab: Tab = .today) {
        self.model = model
        notifier = model.notifier
        _tab = State(initialValue: tab)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            tabs

            switch tab {
            case .today: TodayView(model: model)
            case .stats: StatsView(model: model)
            case .settings: SettingsView(model: model) { tab = .today }
            }

            footer
        }
        .padding(12)
        .frame(width: 340)
        // A faint warm light from the top, like the flame in the logo.
        .background(alignment: .top) {
            LinearGradient(colors: [Color(nsColor: Style.low).opacity(0.13), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 150)
        }
        .tint(Color(nsColor: Style.low))
    }

    /// A pill that slides to the chosen tab.
    private var tabs: some View {
        HStack(spacing: 2) {
            ForEach(Tab.allCases, id: \.self) { item in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { tab = item }
                } label: {
                    Text(item.rawValue)
                        .font(.callout.weight(tab == item ? .semibold : .regular))
                        .foregroundStyle(tab == item ? Color.primary : Color.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background {
                            if tab == item {
                                Capsule().fill(Color.primary.opacity(0.13)).matchedGeometryEffect(id: "tab", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tab == item ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color.primary.opacity(0.06), in: Capsule())
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            if notifier.denied {
                Button { notifier.openSettings() } label: {
                    Label("Notifications are off. Click to turn them on.", systemImage: "bell.slash")
                }
                .buttonStyle(.link)
                .font(.caption)
            }
            if let error = model.saveError {
                Text(error).font(.caption).foregroundStyle(.red)
            }
            HStack(spacing: 5) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .frame(width: 20, height: 20)
                    .accessibilityHidden(true)
                Text("Wickmeter").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Button("Quit Wickmeter") {
                    model.save()
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
}
