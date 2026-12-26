import SwiftUI

/// Keys behind the settings screen. Views read them with `@AppStorage`.
enum Settings {
    static let language = "language"
    static let appearance = "appearance"
    static let units = "units"
    static let gaps = "gaps"
    static let keepAwake = "keepAwake"

    static let all = [language, appearance, units, gaps, keepAwake]
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case chinese = "zh-Hans"
    case english = "en"

    var id: String { rawValue }

    var locale: Locale { Locale(identifier: rawValue) }

    /// Used until the coach picks one: Chinese on a Chinese device, English elsewhere.
    static var device: AppLanguage {
        Locale.preferredLanguages.first?.hasPrefix("zh") == true ? .chinese : .english
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    /// Set on the windows rather than with `preferredColorScheme`, which can't return
    /// an open sheet to the system look.
    @MainActor
    func apply() {
        let style: UIUserInterfaceStyle = switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.overrideUserInterfaceStyle = style }
        }
    }
}

enum Units: String, CaseIterable, Identifiable {
    case metres, feet

    var id: String { rawValue }

    static var regional: Units {
        Locale.current.measurementSystem == .us ? .feet : .metres
    }

    func distance(_ metres: Double) -> String {
        switch self {
        case .metres: String(format: "%.1f m", metres)
        case .feet: String(format: "%.0f ft", metres * 3.28084)
        }
    }

    func speed(_ metresPerSecond: Double) -> String {
        switch self {
        case .metres: String(format: "%.1f m/s", metresPerSecond)
        case .feet: String(format: "%.0f ft/s", metresPerSecond * 3.28084)
        }
    }
}

/// Whose distance to the nearest defender is shown during a rehearsal.
enum GapDisplay: String, CaseIterable, Identifiable {
    case ball, everyone, off

    var id: String { rawValue }
}

extension Locale {
    /// A text in the language chosen in the app, wherever it is drawn. Titles, menus and alerts
    /// come from UIKit, which would otherwise use the device's language.
    func text(_ resource: LocalizedStringResource) -> String {
        var copy = resource
        copy.locale = self
        return String(localized: copy)
    }
}

/// Applies the settings to everything below it.
struct RootView: View {
    @AppStorage(Settings.language) private var language = AppLanguage.device
    @AppStorage(Settings.appearance) private var appearance = Appearance.system

    var body: some View {
        PlayListView()
            .environment(\.locale, language.locale)
            .onAppear { appearance.apply() }
            .onChange(of: appearance) { appearance.apply() }
    }
}
