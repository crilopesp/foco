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

    var usesBlur: Bool {
        switch self {
        case .suave, .medio: return true
        case .opaco: return false
        }
    }

    var material: NSVisualEffectView.Material {
        switch self {
        case .suave: return .underWindowBackground
        case .medio: return .sidebar
        case .opaco: return .windowBackground
        }
    }

    func tintColor(isDark: Bool) -> NSColor {
        let base: NSColor = isDark ? .black : .white
        switch self {
        case .suave:
            return base.withAlphaComponent(isDark ? 0.08 : 0.06)
        case .medio:
            return base.withAlphaComponent(isDark ? 0.42 : 0.30)
        case .opaco:
            return base.withAlphaComponent(1.0)
        }
    }
}

enum BackdropTheme: String, CaseIterable, Identifiable {
    case sistema
    case claro
    case oscuro

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sistema: return "Sistema"
        case .claro: return "Claro"
        case .oscuro: return "Oscuro"
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .sistema: return nil
        case .claro: return NSAppearance(named: .aqua)
        case .oscuro: return NSAppearance(named: .darkAqua)
        }
    }

    func resolvesToDark() -> Bool {
        switch self {
        case .claro: return false
        case .oscuro: return true
        case .sistema:
            let best = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
            return best == .darkAqua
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

    @Published var theme: BackdropTheme {
        didSet {
            UserDefaults.standard.set(theme.rawValue, forKey: Keys.theme)
        }
    }

    private enum Keys {
        static let isEnabled = "foco.isEnabled"
        static let dimMode = "foco.dimMode"
        static let theme = "foco.theme"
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
        if let raw = defaults.string(forKey: Keys.theme),
           let savedTheme = BackdropTheme(rawValue: raw) {
            self.theme = savedTheme
        } else {
            self.theme = .sistema
        }
    }

    func toggle() {
        isEnabled.toggle()
    }
}
