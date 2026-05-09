import Foundation

@MainActor
final class AppSettingsStore: ObservableObject {
    @Published var baseURLString: String
    @Published var foregroundRefreshInterval: TimeInterval
    @Published var backgroundRefreshInterval: TimeInterval

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        baseURLString = defaults.string(forKey: Keys.baseURLString) ?? ""
        foregroundRefreshInterval = defaults.object(forKey: Keys.foregroundRefreshInterval) as? TimeInterval ?? 15
        backgroundRefreshInterval = defaults.object(forKey: Keys.backgroundRefreshInterval) as? TimeInterval ?? 90
    }

    var baseURL: URL? {
        let trimmed = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }
        return URL(string: trimmed)
    }

    func save(baseURLString: String, foregroundRefreshInterval: TimeInterval? = nil, backgroundRefreshInterval: TimeInterval? = nil) {
        let trimmed = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        self.baseURLString = trimmed
        defaults.set(trimmed, forKey: Keys.baseURLString)

        if let foregroundRefreshInterval {
            self.foregroundRefreshInterval = foregroundRefreshInterval
            defaults.set(foregroundRefreshInterval, forKey: Keys.foregroundRefreshInterval)
        }

        if let backgroundRefreshInterval {
            self.backgroundRefreshInterval = backgroundRefreshInterval
            defaults.set(backgroundRefreshInterval, forKey: Keys.backgroundRefreshInterval)
        }
    }

    private enum Keys {
        static let baseURLString = "baseURLString"
        static let foregroundRefreshInterval = "foregroundRefreshInterval"
        static let backgroundRefreshInterval = "backgroundRefreshInterval"
    }
}
