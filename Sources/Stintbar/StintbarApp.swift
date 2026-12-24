import SwiftUI

@main
struct StintbarApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            PopoverView(model: model)
        } label: {
            Image(nsImage: MenuBarImage.make(countdown: model.countdown, dot: model.dot))
        }
        .menuBarExtraStyle(.window)
    }
}
