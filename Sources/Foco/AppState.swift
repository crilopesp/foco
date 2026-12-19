import AppKit
import Combine

enum DimMode: String, CaseIterable, Identifiable {
    case suave
    case medio
    case opaco

    var id: String { rawValue }

    var title: String {
        switch self {
        case .suave: return "Suave"
        case .medio: return "Medio"
        case .opaco: return "Opaco"
        }
    }

    /// Pure Gaussian blur radius applied via CABackdropLayer (no light/dark tint).
    var blurRadius: Double {
        switch self {
        case .suave: return 6.0
        case .medio: return 20.0
        case .opaco: return 48.0
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: Keys.isEnabled)
        }
    }

    @Published var dimMode: DimMode {
        didSet {
            UserDefaults.standard.set(dimMode.rawValue, forKey: Keys.dimMode)
        }
    }

    private enum Keys {
        static let isEnabled = "foco.isEnabled"
        static let dimMode = "foco.dimMode"
    }

    init() {
        let defaults = UserDefaults.standard
        self.isEnabled = defaults.object(forKey: Keys.isEnabled) as? Bool ?? false
        if let raw = defaults.string(forKey: Keys.dimMode),
           let savedMode = DimMode(rawValue: raw) {
            self.dimMode = savedMode
        } else {
            self.dimMode = .medio
        }
    }

    func toggle() {
        isEnabled.toggle()
    }
}
