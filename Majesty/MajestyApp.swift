import SwiftUI

@main
struct MajestyApp: App {
    @StateObject private var controller = AssistantController()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(controller)
        }
        .windowStyle(.automatic)

        MenuBarExtra("Majesty", systemImage: "crown.fill") {
            MenuBarView()
                .environmentObject(controller)
        }
    }
}
