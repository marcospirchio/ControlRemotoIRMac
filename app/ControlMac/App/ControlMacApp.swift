import SwiftUI

@main
struct ControlMacApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("ControlMac", systemImage: "av.remote") {
            PanelView()
                .environment(model)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(model)
        }
    }
}
