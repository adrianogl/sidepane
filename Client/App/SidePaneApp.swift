import SwiftUI

@main
struct SidePaneApp: App {
    @UIApplicationDelegateAdaptor(OrientationLock.self) private var orientationLock

    var body: some Scene {
        WindowGroup {
            MainView()
        }
    }
}
