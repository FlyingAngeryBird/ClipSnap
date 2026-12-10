import Combine
import Foundation
import OSLog
import ServiceManagement

@MainActor
package final class SettingsStore: SettingsStoreProtocol {
    private static let settingsKey = "appSettings"
    private static let logger = Logger(subsystem: "com.clipsnap.app", category: "settings")

    private let defaults: UserDefaults
    private let subject: CurrentValueSubject<AppSettings, Never>

    package init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.data(forKey: Self.settingsKey)
            .flatMap { try? JSONDecoder().decode(AppSettings.self, from: $0) }
        subject = CurrentValueSubject(saved ?? AppSettings())
        if let saved { applyLaunchAtLogin(saved.launchAtLogin) }
    }

    package var settings: AppSettings {
        get { subject.value }
        set {
            let previous = subject.value
            guard previous != newValue else { return }
            do {
                defaults.set(try JSONEncoder().encode(newValue), forKey: Self.settingsKey)
            } catch {
                Self.logger.error("Could not save settings: \(error.localizedDescription, privacy: .private)")
                return
            }
            if previous.launchAtLogin != newValue.launchAtLogin {
                applyLaunchAtLogin(newValue.launchAtLogin)
            }
            subject.send(newValue)
        }
    }

    package var settingsPublisher: AnyPublisher<AppSettings, Never> {
        subject.eraseToAnyPublisher()
    }

    package func resetToDefaults() {
        settings = AppSettings()
    }

    private func applyLaunchAtLogin(_ enabled: Bool) {
        let bundle = Bundle.main
        guard bundle.bundleURL.pathExtension.lowercased() == "app", bundle.bundleIdentifier != nil else { return }
        let service = SMAppService.mainApp
        do {
            switch (enabled, service.status) {
            case (true, .notRegistered), (true, .notFound):
                try service.register()
            case (false, .enabled), (false, .requiresApproval):
                try service.unregister()
            default:
                break
            }
        } catch {
            Self.logger.error("Could not update launch at login: \(error.localizedDescription, privacy: .private)")
        }
    }
}
