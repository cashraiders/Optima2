import Foundation
import Observation

enum ForgeStation: String, Hashable {
    case bench = "Bench", instruments = "Scope", board = "Board", settings = "Settings"
}

enum ForgePanel: String, Identifiable {
    case projects, library, part, connections, checks, nets, exports, setup, boardChecks, guide, onboarding, about, privacy, service
    var id: String { rawValue }
}

@MainActor
@Observable
final class ForgeBridge {
    var station: ForgeStation = .bench
    var panel: ForgePanel?
    var onboarding: Bool
    var report: String?

    init(showOnboarding: Bool = false) {
        onboarding = showOnboarding
    }

    func open(_ panel: ForgePanel) { self.panel = panel }

    func navigate(_ station: ForgeStation) {
        panel = nil
        self.station = station
    }
}
