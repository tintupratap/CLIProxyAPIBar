import AppKit
import Foundation

struct AccountRowViewModel {
    let account: ManagedAccount
    let usage: UsageSnapshot?

    var title: String {
        if let label = account.label?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty {
            return label
        }
        return account.name
    }

    var subtitle: String {
        let primary = account.email?.nonEmpty ?? account.account?.nonEmpty ?? account.accountType?.nonEmpty ?? "No identity"
        let source = account.runtimeOnly ? "Runtime" : account.source.capitalized
        return "\(primary) • \(source)"
    }

    var providerLabel: String {
        account.provider.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    var statusLabel: String {
        if account.disabled {
            return "Disabled"
        }
        if account.unavailable {
            return "Unavailable"
        }
        let trimmed = account.status.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Unknown" : trimmed.capitalized
    }

    var statusColor: NSColor {
        if account.disabled {
            return .systemGray
        }
        if account.unavailable {
            return .systemOrange
        }
        switch account.status.lowercased() {
        case "active":
            return .systemGreen
        case "disabled":
            return .systemGray
        case "error", "failed":
            return .systemRed
        default:
            return .systemBlue
        }
    }

    var priorityText: String {
        account.priority == 0 ? "Default" : "P\(account.priority)"
    }

    var statusMessage: String? {
        account.statusMessage.nonEmpty
    }

    var lastHourActivityText: String {
        let total = account.recentRequests.suffix(6).reduce(0) { $0 + $1.success + $1.failed }
        return "\(total) req / hour"
    }

    var rollingWindowText: String {
        let total = account.recentRequests.reduce(0) { $0 + $1.success + $1.failed }
        return "\(total) req / 200m"
    }

    var successFailureText: String {
        "\(account.success) ok • \(account.failed) fail"
    }

    var compactStatsText: String {
        "\(statusLabel) • \(priorityText) • \(successFailureText)"
    }

    var activitySummaryText: String {
        "\(lastHourActivityText) • \(rollingWindowText)"
    }

    var planBadge: String? {
        switch (account.planType ?? usage?.planType)?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "pro":
            return "Pro"
        case "prolite":
            return "Pro Lite"
        case "go":
            return "Go"
        case "plus":
            return "Plus"
        default:
            return nil
        }
    }

    var planProgress: Double? {
        guard let start = account.subscriptionStart, let end = account.subscriptionEnd, end > start else {
            return nil
        }
        let now = Date()
        if now <= start {
            return 0
        }
        if now >= end {
            return 1
        }
        return now.timeIntervalSince(start) / end.timeIntervalSince(start)
    }

    var planFooter: String {
        if let end = account.subscriptionEnd {
            return "Plan expires \(Self.makeRelativeDateFormatter().localizedString(for: end, relativeTo: Date()))"
        }
        return "Plan expiry unavailable"
    }

    var primaryUsageProgress: Double? {
        usage?.primaryRemainingProgress
    }

    var weeklyUsageProgress: Double? {
        usage?.weeklyRemainingProgress
    }

    var primaryUsageFooter: String {
        var parts = [Self.resetAtText(usage?.primaryResetAt)]
        if let summary = creditsSummary {
            parts.append(summary)
        }
        return parts.joined(separator: " • ")
    }

    var weeklyUsageFooter: String {
        Self.resetAtText(usage?.weeklyResetAt)
    }

    var creditsSummary: String? {
        guard let usage else { return nil }
        if usage.unlimitedCredits == true {
            return "Unlimited credits remaining"
        }
        if let balance = usage.creditsBalance?.nonEmpty {
            return "\(balance) credits remaining"
        }
        if usage.hasCredits == false {
            return "No credits remaining"
        }
        return nil
    }

    var additionalRateLimits: [AdditionalRateLimit] {
        usage?.additionalRateLimits ?? []
    }

    var timestampItems: [(String, String)] {
        [
            ("Created", Self.timestamp(account.createdAt)),
            ("Updated", Self.timestamp(account.updatedAt)),
            ("Refreshed", Self.timestamp(account.lastRefresh)),
            ("Retry", Self.timestamp(account.nextRetryAfter))
        ].filter { $0.1 != "—" }
    }

    private static func timestamp(_ date: Date?) -> String {
        guard let date else {
            return "—"
        }
        return timestampFormatter.string(from: date)
    }

    static func resetAtText(_ date: Date?) -> String {
        guard let date else {
            return "Reset unavailable"
        }
        return resetAtFormatter.string(from: date)
    }

    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    private static let resetAtFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd/MM, HH:mm"
        return formatter
    }()

    private static func makeRelativeDateFormatter() -> RelativeDateTimeFormatter {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter
    }
}

private extension String {
    var nonEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
