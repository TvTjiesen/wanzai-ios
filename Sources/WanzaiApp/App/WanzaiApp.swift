import SwiftUI
import WanzaiCore

@main
struct WanzaiApp: App {
    @State private var graph = AppGraph.demo()

    private var preferredScheme: ColorScheme? {
        switch graph.theme.colorSchemeMode {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var body: some Scene {
        WindowGroup {
            WanzaiMainShell()
                .environment(graph)
                .preferredColorScheme(preferredScheme)
                .tint(WanzaiBrand.qingdaiTeal)
        }
    }
}
