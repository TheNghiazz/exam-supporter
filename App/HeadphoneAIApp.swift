import SwiftUI

@main
struct HeadphoneAIApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase
    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                .onChange(of: scenePhase) { _, value in
                    if value == .background { model.backgrounded() }
                }
        }
    }
}
