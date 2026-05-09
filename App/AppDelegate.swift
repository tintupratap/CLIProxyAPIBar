import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settingsStore = AppSettingsStore()
    private let keychain = ManagementKeychain()
    private let launchAtLoginController = LaunchAtLoginController()
    private lazy var accountsStore = AccountsStore(settingsStore: settingsStore, keychain: keychain)
    private var menuBarController: MenuBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let rootView = MenuBarRootView(
            accountsStore: accountsStore,
            settingsStore: settingsStore,
            launchAtLoginController: launchAtLoginController,
            keychain: keychain
        )
        menuBarController = MenuBarController(rootView: rootView) { [weak self] isPresented in
            self?.accountsStore.setPanelPresented(isPresented)
        }
        accountsStore.start()
    }
}
