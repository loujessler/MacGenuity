//
//  AppSettings.swift
//  MacGenuity
//
//  User-configurable preferences. Storage is plain UserDefaults.
//

import AppKit
import ServiceManagement

enum AppTheme: String {
    case system, light, dark

    @MainActor func apply() {
        let name: NSAppearance.Name?
        switch self {
        case .system: name = nil
        case .light: name = .aqua
        case .dark: name = .darkAqua
        }
        NSApplication.shared.appearance = name.flatMap(NSAppearance.init(named:))
    }
}

@MainActor
final class AppSettings: ObservableObject {
    static let availableLanguages = Bundle.main.localizations.filter { $0 != "Base" }.sorted()

    let languageAtLaunch: String?
    @Published var theme: AppTheme {
        didSet {
            defaults.set(theme.rawValue, forKey: Keys.theme)
            theme.apply()
        }
    }

    @Published var language: String? {
        didSet {
            if let language {
                defaults.set([language], forKey: Keys.appleLanguages)
            } else {
                defaults.removeObject(forKey: Keys.appleLanguages)
            }
        }
    }

    @Published var smoothScrolling: Bool {
        didSet { defaults.set(smoothScrolling, forKey: Keys.smoothScrolling) }
    }

    static let scrollSpeedRange = 0.5...3.0

    static func validScrollSpeed(_ value: Double) -> Double {
        scrollSpeedRange.contains(value) ? value : 1
    }

    @Published var scrollSpeed: Double {
        didSet { defaults.set(scrollSpeed, forKey: Keys.scrollSpeed) }
    }

    @Published var reverseScrolling: Bool {
        didSet { defaults.set(reverseScrolling, forKey: Keys.reverseScrolling) }
    }

    @Published var showBatteryPercent: Bool {
        didSet { defaults.set(showBatteryPercent, forKey: Keys.showBatteryPercent) }
    }

    @Published var refreshInterval: TimeInterval {
        didSet { defaults.set(refreshInterval, forKey: Keys.refreshInterval) }
    }

    @Published var lowBatteryWarningEnabled: Bool {
        didSet { defaults.set(lowBatteryWarningEnabled, forKey: Keys.lowBatteryWarningEnabled) }
    }

    @Published var lowBatteryThreshold: Int {
        didSet { defaults.set(lowBatteryThreshold, forKey: Keys.lowBatteryThreshold) }
    }

    @Published private(set) var launchAtLogin: Bool
    @Published private(set) var launchAtLoginError: String?

    private let defaults = UserDefaults.standard
    private let logger: LoggerType

    init(logger: LoggerType = FileLogger.shared) {
        self.logger = logger
        // Only the app domain distinguishes an explicit choice from the inherited system languages.
        if let id = Bundle.main.bundleIdentifier,
           let languages = defaults.persistentDomain(forName: id)?[Keys.appleLanguages] as? [String],
           !languages.isEmpty {
            languageAtLaunch = Bundle.preferredLocalizations(from: Self.availableLanguages, forPreferences: languages).first
        } else {
            languageAtLaunch = nil
        }
        language = languageAtLaunch
        theme = defaults.string(forKey: Keys.theme).flatMap(AppTheme.init(rawValue:)) ?? .system
        smoothScrolling = defaults.bool(forKey: Keys.smoothScrolling)
        reverseScrolling = defaults.bool(forKey: Keys.reverseScrolling)
        scrollSpeed = Self.validScrollSpeed(defaults.double(forKey: Keys.scrollSpeed))
        self.showBatteryPercent       = defaults.object(forKey: Keys.showBatteryPercent) as? Bool ?? true
        self.refreshInterval          = defaults.object(forKey: Keys.refreshInterval) as? TimeInterval ?? 60
        self.lowBatteryWarningEnabled = defaults.object(forKey: Keys.lowBatteryWarningEnabled) as? Bool ?? true
        self.lowBatteryThreshold      = defaults.object(forKey: Keys.lowBatteryThreshold) as? Int ?? 20
        self.launchAtLogin            = SMAppService.mainApp.status == .enabled
        theme.apply()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled
            launchAtLoginError = nil
            logger.info(.settings, "launchAtLogin=\(launchAtLogin)")
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
            launchAtLoginError = error.localizedDescription
            logger.error(.settings, "launchAtLogin failed: \(error.localizedDescription)")
        }
    }

    func refreshLaunchAtLoginStatus() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private enum Keys {
        static let appleLanguages = "AppleLanguages"
        static let theme = "theme"
        static let smoothScrolling = "smoothScrolling"
        static let reverseScrolling = "reverseScrolling"
        static let scrollSpeed = "scrollSpeed"
        static let showBatteryPercent = "showBatteryPercent"
        static let refreshInterval = "refreshInterval"
        static let lowBatteryWarningEnabled = "lowBatteryWarningEnabled"
        static let lowBatteryThreshold = "lowBatteryThreshold"
    }
}
