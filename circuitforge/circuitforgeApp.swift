import SwiftUI

@main
struct CircuitForgeTerminalApp: App {
    @UIApplicationDelegateAdaptor(VoltarcAppLifecycleAnchor.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            VoltarcPortalShell(loader: ForgeWarmupStage()) {
                ContentView()
            }
        }
    }
}

private struct ForgeWarmupStage: View {
    var body: some View {
        ZStack {
            ForgeBackdrop()
            ForgeIgnition()
        }
        .preferredColorScheme(.dark)
    }
}
