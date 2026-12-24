import SwiftUI

@main
struct StintbarApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            PopoverView(model: model)
        } label: {
            let shown = model.menuBar
            Image(nsImage: MenuBarImage.make(countdown: shown.countdown, dot: model.dot, name: shown.name))
        }
        .menuBarExtraStyle(.window)
    }
}
