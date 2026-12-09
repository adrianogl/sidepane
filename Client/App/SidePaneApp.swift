import SwiftUI

@main
struct SidePaneApp: App {
    @UIApplicationDelegateAdaptor(OrientationLock.self) private var orientationLock

    var body: some Scene {
        WindowGroup {
            if LaunchOptions.keyboardPreview {
                KeyboardPreview()
            } else if LaunchOptions.mediaPreview {
                MediaPreview()
            } else if LaunchOptions.performancePreview {
                PerformancePreview()
            } else {
                MainView()
            }
        }
    }
}
