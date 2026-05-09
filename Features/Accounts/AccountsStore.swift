import Combine
import Foundation

@MainActor
final class AccountsStore: ObservableObject {
    @Published private(set) var accounts: [ManagedAccount] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isRefreshing = false
    @Published private(set) var lastRefresh: Date?
    @Published var errorMessage: String?
    @Published var selectedProviders: Set<String> = []
    @Published var showDisabledOnly = false
    @Published var showUnavailableOnly = false
    @Published var includeRuntimeOnly = true
    @Published private(set) var modelsByAccountName: [String: [AccountModelDTO]] = [:]
    @Published private(set) var loadingModelNames: Set<String> = []
    @Published private(set) var modelErrors: [String: String] = [:]
    @Published private(set) var usageByAccountID: [String: UsageSnapshot] = [:]
    @Published private(set) var loadingUsageAccountIDs: Set<String> = []
    @Published private(set) var usageErrorsByAccountID: [String: String] = [:]

    private let settingsStore: AppSettingsStore
    private let keychain: ManagementKeychain
    private var pollingTask: Task<Void, Never>?
    private var panelPresented = false
    private var lastUsageRefreshByAccountID: [String: Date] = [:]
    private let usageCacheLifetime: TimeInterval = 45

    init(settingsStore: AppSettingsStore, keychain: ManagementKeychain) {
        self.settingsStore = settingsStore
        self.keychain = keychain
    }

    var hasCredentials: Bool {
        settingsStore.baseURL != nil && !keychain.loadKey().isEmpty
    }

    var providerOptions: [String] {
        Array(Set(accounts.map { normalizedProvider($0.provider) })).sorted()
    }

    var filteredAccounts: [ManagedAccount] {
        accounts
            .filter { account in
                let provider = normalizedProvider(account.provider)
                let matchesProvider = selectedProviders.isEmpty || selectedProviders.contains(provider)
                let matchesDisabled = !showDisabledOnly || account.disabled
                let matchesUnavailable = !showUnavailableOnly || account.unavailable
                let matchesRuntime = includeRuntimeOnly || !account.runtimeOnly
                return matchesProvider && matchesDisabled && matchesUnavailable && matchesRuntime
            }
            .sorted(by: compareAccounts)
    }

    var disabledCount: Int {
        accounts.filter(\.disabled).count
    }

    func start() {
        restartPolling()
    }

    func setPanelPresented(_ isPresented: Bool) {
        panelPresented = isPresented
        restartPolling()
    }

    func saveSettings(baseURLString: String, managementKey: String) async {
        settingsStore.save(baseURLString: baseURLString)
        _ = keychain.saveKey(managementKey.trimmingCharacters(in: .whitespacesAndNewlines))
        errorMessage = nil
        await refresh(forceLoadingState: true)
        restartPolling()
    }

    func refresh(forceLoadingState: Bool = false) async {
        guard let client = makeClient() else {
            accounts = []
            lastRefresh = nil
            if forceLoadingState {
                errorMessage = ManagementAPIError.missingConfiguration.errorDescription
            }
            return
        }

        if forceLoadingState || accounts.isEmpty {
            isLoading = true
        } else {
            isRefreshing = true
        }

        defer {
            isLoading = false
            isRefreshing = false
        }

        do {
            let fetched = try await client.fetchAuthFiles()
            accounts = fetched
            lastRefresh = Date()
            errorMessage = nil
            trimCaches()
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func loadModelsIfNeeded(for account: ManagedAccount) async {
        if modelsByAccountName[account.name] != nil || loadingModelNames.contains(account.name) {
            return
        }
        await loadModels(for: account)
    }

    func loadModels(for account: ManagedAccount) async {
        guard let client = makeClient() else {
            modelErrors[account.name] = ManagementAPIError.missingConfiguration.localizedDescription
            return
        }

        loadingModelNames.insert(account.name)
        modelErrors[account.name] = nil
        defer { loadingModelNames.remove(account.name) }

        do {
            let models = try await client.fetchModels(name: account.name)
            modelsByAccountName[account.name] = models.sorted {
                ($0.displayName ?? $0.id).localizedCaseInsensitiveCompare($1.displayName ?? $1.id) == .orderedAscending
            }
        } catch {
            modelErrors[account.name] = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func loadUsageIfNeeded(for account: ManagedAccount) async {
        guard account.isCodexLike else {
            return
        }
        if loadingUsageAccountIDs.contains(account.id) {
            return
        }
        if let lastRefresh = lastUsageRefreshByAccountID[account.id],
           Date().timeIntervalSince(lastRefresh) < usageCacheLifetime,
           usageByAccountID[account.id] != nil {
            return
        }
        await loadUsage(for: account)
    }

    func loadUsage(for account: ManagedAccount) async {
        guard account.isCodexLike else {
            return
        }
        guard let authIndex = account.authIndex?.trimmingCharacters(in: .whitespacesAndNewlines), !authIndex.isEmpty else {
            usageErrorsByAccountID[account.id] = "Usage telemetry is unavailable for this account."
            return
        }
        guard let client = makeClient() else {
            usageErrorsByAccountID[account.id] = ManagementAPIError.missingConfiguration.localizedDescription
            return
        }

        loadingUsageAccountIDs.insert(account.id)
        usageErrorsByAccountID[account.id] = nil
        defer { loadingUsageAccountIDs.remove(account.id) }

        do {
            if let snapshot = try await client.fetchUsage(authIndex: authIndex) {
                usageByAccountID[account.id] = snapshot
                usageErrorsByAccountID[account.id] = nil
                lastUsageRefreshByAccountID[account.id] = Date()
            } else {
                usageByAccountID[account.id] = nil
                usageErrorsByAccountID[account.id] = "Usage telemetry is unavailable for this account."
                lastUsageRefreshByAccountID[account.id] = Date()
            }
        } catch {
            usageErrorsByAccountID[account.id] = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func setDisabled(_ account: ManagedAccount, disabled: Bool) async {
        guard let client = makeClient() else {
            errorMessage = ManagementAPIError.missingConfiguration.errorDescription
            return
        }

        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else {
            return
        }

        let previous = accounts[index]
        accounts[index].disabled = disabled
        accounts[index].status = disabled ? "disabled" : "active"
        accounts[index].statusMessage = disabled ? "disabled via management API" : ""
        accounts[index].updatedAt = Date()

        do {
            try await client.updateDisabled(name: account.name, disabled: disabled)
            await refresh()
        } catch {
            accounts[index] = previous
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func changePriority(_ account: ManagedAccount, delta: Int) async {
        guard let client = makeClient() else {
            errorMessage = ManagementAPIError.missingConfiguration.errorDescription
            return
        }

        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else {
            return
        }

        let nextPriority = max(-100, min(100, accounts[index].priority + delta))
        if nextPriority == accounts[index].priority {
            return
        }

        let previous = accounts[index]
        accounts[index].priority = nextPriority
        accounts[index].updatedAt = Date()

        do {
            try await client.updatePriority(name: account.name, priority: nextPriority)
            await refresh()
        } catch {
            accounts[index] = previous
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func toggleProvider(_ provider: String) {
        let normalized = normalizedProvider(provider)
        if selectedProviders.contains(normalized) {
            selectedProviders.remove(normalized)
        } else {
            selectedProviders.insert(normalized)
        }
    }

    func clearProviderFilter() {
        selectedProviders.removeAll()
    }

    func models(for account: ManagedAccount) -> [AccountModelDTO] {
        modelsByAccountName[account.name] ?? []
    }

    func modelError(for account: ManagedAccount) -> String? {
        modelErrors[account.name]
    }

    func usage(for account: ManagedAccount) -> UsageSnapshot? {
        usageByAccountID[account.id]
    }

    func usageError(for account: ManagedAccount) -> String? {
        usageErrorsByAccountID[account.id]
    }

    func isLoadingUsage(for account: ManagedAccount) -> Bool {
        loadingUsageAccountIDs.contains(account.id)
    }

    func isUsageSupported(for account: ManagedAccount) -> Bool {
        account.isCodexLike
    }

    func isLoadingModels(for account: ManagedAccount) -> Bool {
        loadingModelNames.contains(account.name)
    }

    private func restartPolling() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            guard let self else { return }
            await self.refresh()
            while !Task.isCancelled {
                let interval = self.panelPresented ? self.settingsStore.foregroundRefreshInterval : self.settingsStore.backgroundRefreshInterval
                let duration = UInt64(max(interval, 5) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: duration)
                if Task.isCancelled {
                    break
                }
                await self.refresh()
            }
        }
    }

    private func makeClient() -> ManagementAPIClient? {
        guard let baseURL = settingsStore.baseURL else {
            return nil
        }
        let key = keychain.loadKey().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            return nil
        }
        return ManagementAPIClient(credentials: ManagementCredentials(baseURL: baseURL, managementKey: key))
    }

    private func trimCaches() {
        let validNames = Set(accounts.map(\.name))
        modelsByAccountName = modelsByAccountName.filter { validNames.contains($0.key) }
        modelErrors = modelErrors.filter { validNames.contains($0.key) }
        loadingModelNames = loadingModelNames.filter { validNames.contains($0) }

        let validIDs = Set(accounts.map(\.id))
        usageByAccountID = usageByAccountID.filter { validIDs.contains($0.key) }
        usageErrorsByAccountID = usageErrorsByAccountID.filter { validIDs.contains($0.key) }
        loadingUsageAccountIDs = loadingUsageAccountIDs.filter { validIDs.contains($0) }
        lastUsageRefreshByAccountID = lastUsageRefreshByAccountID.filter { validIDs.contains($0.key) }
    }

    private func normalizedProvider(_ provider: String) -> String {
        provider.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private func compareAccounts(lhs: ManagedAccount, rhs: ManagedAccount) -> Bool {
        if lhs.disabled != rhs.disabled {
            return rhs.disabled
        }
        if lhs.unavailable != rhs.unavailable {
            return !lhs.unavailable
        }
        if lhs.priority != rhs.priority {
            return lhs.priority > rhs.priority
        }
        if normalizedProvider(lhs.provider) != normalizedProvider(rhs.provider) {
            return normalizedProvider(lhs.provider) < normalizedProvider(rhs.provider)
        }
        return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
    }
}
