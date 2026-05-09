import AppKit
import SwiftUI

struct MenuBarRootView: View {
    @ObservedObject var accountsStore: AccountsStore
    @ObservedObject var settingsStore: AppSettingsStore
    @ObservedObject var launchAtLoginController: LaunchAtLoginController
    let keychain: ManagementKeychain

    @State private var expandedAccountIDs: Set<String> = []
    @State private var showsSettings = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            if accountsStore.hasCredentials {
                content
            } else {
                onboarding
            }

            Divider()
            footer
        }
        .frame(width: 450, height: 600)
        .background(Color(nsColor: .windowBackgroundColor))
        .sheet(isPresented: $showsSettings) {
            SettingsView(
                baseURL: settingsStore.baseURLString,
                managementKey: keychain.loadKey(),
                foregroundRefreshInterval: settingsStore.foregroundRefreshInterval,
                backgroundRefreshInterval: settingsStore.backgroundRefreshInterval,
                launchAtLoginEnabled: launchAtLoginController.isEnabled
            ) { baseURL, managementKey, foregroundRefreshInterval, backgroundRefreshInterval, launchAtLoginEnabled in
                settingsStore.save(
                    baseURLString: baseURL,
                    foregroundRefreshInterval: foregroundRefreshInterval,
                    backgroundRefreshInterval: backgroundRefreshInterval
                )
                await accountsStore.saveSettings(baseURLString: baseURL, managementKey: managementKey)
                if launchAtLoginEnabled != launchAtLoginController.isEnabled {
                    try launchAtLoginController.setEnabled(launchAtLoginEnabled)
                } else {
                    launchAtLoginController.refresh()
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("CLIProxyAPIBar")
                    .font(.system(size: 16, weight: .semibold))
                Text(statusSummary)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    Task {
                        await accountsStore.refresh(forceLoadingState: true)
                    }
                } label: {
                    Image(systemName: accountsStore.isRefreshing ? "arrow.triangle.2.circlepath.circle.fill" : "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Refresh")

                Button {
                    launchAtLoginController.refresh()
                    showsSettings = true
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.borderless)
                .help("Settings")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var onboarding: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Add your CLIProxyAPI URL and management key to start monitoring accounts.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)

            Button("Configure CLIProxyAPIBar") {
                launchAtLoginController.refresh()
                showsSettings = true
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(18)
    }

    private var content: some View {
        VStack(spacing: 0) {
            filters

            if let errorMessage = accountsStore.errorMessage {
                Text(errorMessage)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            }

            if accountsStore.isLoading && accountsStore.accounts.isEmpty {
                ProgressView("Loading accounts...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if accountsStore.filteredAccounts.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No accounts match the active filters.")
                        .font(.system(size: 13, weight: .medium))
                    Text("Adjust the provider or status switches to show more accounts.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(20)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(accountsStore.filteredAccounts) { account in
                            AccountCardView(
                                account: account,
                                viewModel: AccountRowViewModel(account: account, usage: accountsStore.usage(for: account)),
                                modelError: accountsStore.modelError(for: account),
                                usageError: accountsStore.usageError(for: account),
                                models: accountsStore.models(for: account),
                                isLoadingModels: accountsStore.isLoadingModels(for: account),
                                isLoadingUsage: accountsStore.isLoadingUsage(for: account),
                                isUsageSupported: accountsStore.isUsageSupported(for: account),
                                isExpanded: expandedAccountIDs.contains(account.id),
                                onToggleExpanded: {
                                    toggleExpanded(account)
                                },
                                onToggleDisabled: { disabled in
                                    Task {
                                        await accountsStore.setDisabled(account, disabled: disabled)
                                    }
                                },
                                onChangePriority: { delta in
                                    Task {
                                        await accountsStore.changePriority(account, delta: delta)
                                    }
                                },
                                onLoadModels: {
                                    Task {
                                        await accountsStore.loadModelsIfNeeded(for: account)
                                    }
                                },
                                onLoadUsage: {
                                    Task {
                                        await accountsStore.loadUsage(for: account)
                                    }
                                }
                            )
                        }
                    }
                    .padding(12)
                }
            }
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    FilterChip(title: "All", isActive: accountsStore.selectedProviders.isEmpty) {
                        accountsStore.clearProviderFilter()
                    }

                    ForEach(accountsStore.providerOptions, id: \.self) { provider in
                        let isActive = accountsStore.selectedProviders.isEmpty || accountsStore.selectedProviders.contains(provider)
                        FilterChip(title: provider.uppercased(), isActive: isActive) {
                            accountsStore.toggleProvider(provider)
                        }
                    }
                }
                .padding(.horizontal, 12)
            }

            HStack(spacing: 6) {
                ToggleChip(title: "Disabled", isOn: $accountsStore.showDisabledOnly)
                ToggleChip(title: "Unavailable", isOn: $accountsStore.showUnavailableOnly)
                ToggleChip(title: "Runtime", isOn: $accountsStore.includeRuntimeOnly)
            }
            .padding(.horizontal, 12)
        }
        .padding(.vertical, 10)
    }

    private var footer: some View {
        HStack {
            Spacer()
            Button("Exit") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var statusSummary: String {
        if !accountsStore.hasCredentials {
            return "Not configured"
        }

        let total = accountsStore.accounts.count
        let disabled = accountsStore.disabledCount
        if let lastRefresh = accountsStore.lastRefresh {
            return "\(total) accounts • \(disabled) disabled • \(relativeDate(lastRefresh))"
        }
        return "\(total) accounts • \(disabled) disabled"
    }

    private func relativeDate(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    private func toggleExpanded(_ account: ManagedAccount) {
        if expandedAccountIDs.contains(account.id) {
            expandedAccountIDs.remove(account.id)
        } else {
            expandedAccountIDs.insert(account.id)
            Task {
                await accountsStore.loadModelsIfNeeded(for: account)
            }
            Task {
                await accountsStore.loadUsageIfNeeded(for: account)
            }
        }
    }
}

private struct AccountCardView: View {
    let account: ManagedAccount
    let viewModel: AccountRowViewModel
    let modelError: String?
    let usageError: String?
    let models: [AccountModelDTO]
    let isLoadingModels: Bool
    let isLoadingUsage: Bool
    let isUsageSupported: Bool
    let isExpanded: Bool
    let onToggleExpanded: () -> Void
    let onToggleDisabled: (Bool) -> Void
    let onChangePriority: (Int) -> Void
    let onLoadModels: () -> Void
    let onLoadUsage: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: onToggleExpanded) {
                HStack(alignment: .top, spacing: 10) {
                    Circle()
                        .fill(Color(nsColor: viewModel.statusColor))
                        .frame(width: 8, height: 8)
                        .padding(.top, 4)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .center, spacing: 6) {
                            Text(viewModel.title)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)

                            Text(viewModel.providerLabel)
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(Color.primary.opacity(0.07))
                                )

                            if let badge = viewModel.planBadge {
                                SubscriptionBadgeView(title: badge)
                            }

                            Spacer(minLength: 8)

                            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }

                        Text(viewModel.subtitle)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)

                        Text(viewModel.compactStatsText)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                RequestSparklineView(buckets: account.recentRequests)
                    .frame(width: 118, height: 24)
                Text(viewModel.activitySummaryText)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(viewModel.priorityText)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
                Button {
                    onChangePriority(-1)
                } label: {
                    Image(systemName: "minus.circle")
                }
                .buttonStyle(.borderless)
                .controlSize(.small)
                Button {
                    onChangePriority(1)
                } label: {
                    Image(systemName: "plus.circle")
                }
                .buttonStyle(.borderless)
                .controlSize(.small)
                Toggle("Enabled", isOn: Binding(
                    get: { !account.disabled },
                    set: { onToggleDisabled(!$0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.mini)
                .labelsHidden()
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    UsageBarView(
                        title: "5-hour remaining",
                        progress: viewModel.primaryUsageProgress,
                        tint: .blue,
                        footer: primaryUsageFooter
                    )

                    UsageBarView(
                        title: "Weekly remaining",
                        progress: viewModel.weeklyUsageProgress,
                        tint: .purple,
                        footer: weeklyUsageFooter
                    )

                    if isUsageSupported, !isLoadingUsage, (usageError != nil || viewModel.usage == nil) {
                        Button("Reload usage", action: onLoadUsage)
                            .buttonStyle(.borderless)
                            .font(.system(size: 10, weight: .semibold))
                    }

                    if !viewModel.additionalRateLimits.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Additional limits")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)

                            ForEach(viewModel.additionalRateLimits, id: \.self) { rateLimit in
                                UsageBarView(
                                    title: "\(rateLimit.name) 5-hour remaining",
                                    progress: rateLimit.primaryRemainingProgress,
                                    tint: .orange,
                                    footer: AccountRowViewModel.resetAtText(rateLimit.primaryResetAt)
                                )

                                UsageBarView(
                                    title: "\(rateLimit.name) weekly remaining",
                                    progress: rateLimit.weeklyRemainingProgress,
                                    tint: .orange,
                                    footer: AccountRowViewModel.resetAtText(rateLimit.weeklyResetAt)
                                )
                            }
                        }
                    }

                    UsageBarView(
                        title: "Plan window",
                        progress: viewModel.planProgress,
                        tint: .green,
                        footer: viewModel.planFooter
                    )

                    if let statusMessage = viewModel.statusMessage {
                        Text(statusMessage)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }

                    if !viewModel.timestampItems.isEmpty {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 6) {
                            ForEach(viewModel.timestampItems, id: \.0) { item in
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.0)
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    Text(item.1)
                                        .font(.system(size: 10))
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Models")
                                .font(.system(size: 10, weight: .semibold))
                            Spacer()
                            if isLoadingModels {
                                ProgressView()
                                    .controlSize(.small)
                            } else if models.isEmpty {
                                Button("Load models", action: onLoadModels)
                                    .buttonStyle(.borderless)
                                    .font(.system(size: 10, weight: .semibold))
                            }
                        }

                        if let modelError {
                            Text(modelError)
                                .font(.system(size: 9))
                                .foregroundStyle(.red)
                        } else if models.isEmpty {
                            Text("No models cached yet.")
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        } else {
                            FlowLayout(items: models, spacing: 4) { model in
                                Text(model.displayName ?? model.id)
                                    .font(.system(size: 9, weight: .medium))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 4)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(Color.primary.opacity(0.07))
                                    )
                            }
                        }
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }

    private var primaryUsageFooter: String {
        if !isUsageSupported {
            return "Telemetry unavailable from CLIProxyAPI"
        }
        if let usageError, viewModel.usage == nil {
            return usageError
        }
        if isLoadingUsage, viewModel.usage == nil {
            return "Loading usage..."
        }
        if viewModel.usage == nil {
            return "Usage telemetry unavailable for this account."
        }
        return viewModel.primaryUsageFooter
    }

    private var weeklyUsageFooter: String {
        if !isUsageSupported {
            return "Telemetry unavailable from CLIProxyAPI"
        }
        if let usageError, viewModel.usage == nil {
            return usageError
        }
        if isLoadingUsage, viewModel.usage == nil {
            return "Loading usage..."
        }
        if viewModel.usage == nil {
            return "Usage telemetry unavailable for this account."
        }
        return viewModel.weeklyUsageFooter
    }
}

private struct FilterChip: View {
    let title: String
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    Capsule(style: .continuous)
                        .fill(isActive ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.06))
                )
        }
        .buttonStyle(.plain)
    }
}

private struct ToggleChip: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    Capsule(style: .continuous)
                        .fill(isOn ? Color.primary.opacity(0.12) : Color.primary.opacity(0.05))
                )
        }
        .buttonStyle(.plain)
    }
}

private struct FlowLayout<Data: RandomAccessCollection, Content: View>: View where Data.Element: Hashable {
    let items: Data
    let spacing: CGFloat
    let content: (Data.Element) -> Content

    init(items: Data, spacing: CGFloat, @ViewBuilder content: @escaping (Data.Element) -> Content) {
        self.items = items
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            let rows = makeRows(Array(items))
            ForEach(rows.indices, id: \.self) { rowIndex in
                HStack(spacing: spacing) {
                    ForEach(rows[rowIndex], id: \.self) { item in
                        content(item)
                    }
                }
            }
        }
    }

    private func makeRows(_ items: [Data.Element]) -> [[Data.Element]] {
        guard !items.isEmpty else {
            return []
        }
        return stride(from: 0, to: items.count, by: 4).map { index in
            Array(items[index ..< min(index + 4, items.count)])
        }
    }
}
