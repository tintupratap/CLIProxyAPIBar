import Foundation

struct AuthFilesResponse: Decodable {
    let files: [AuthFileDTO]
}

struct AuthFileDTO: Decodable {
    let id: String
    let authIndex: String?
    let name: String
    let type: String?
    let provider: String?
    let label: String?
    let status: String?
    let statusMessage: String?
    let disabled: Bool?
    let unavailable: Bool?
    let runtimeOnly: Bool?
    let source: String?
    let size: Int64?
    let success: Int64?
    let failed: Int64?
    let recentRequests: [RecentRequestBucketDTO]?
    let email: String?
    let accountType: String?
    let account: String?
    let createdAt: Date?
    let updatedAt: Date?
    let lastRefresh: Date?
    let nextRetryAfter: Date?
    let priority: Int?
    let note: String?
    let idToken: CodexIDTokenDTO?

    enum CodingKeys: String, CodingKey {
        case id
        case authIndex = "auth_index"
        case name
        case type
        case provider
        case label
        case status
        case statusMessage = "status_message"
        case disabled
        case unavailable
        case runtimeOnly = "runtime_only"
        case source
        case size
        case success
        case failed
        case recentRequests = "recent_requests"
        case email
        case accountType = "account_type"
        case account
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case lastRefresh = "last_refresh"
        case nextRetryAfter = "next_retry_after"
        case priority
        case note
        case idToken = "id_token"
    }
}

struct RecentRequestBucketDTO: Decodable, Hashable {
    let time: String
    let success: Int
    let failed: Int
}

struct CodexIDTokenDTO: Decodable, Hashable {
    let chatgptAccountID: String?
    let planType: String?
    let chatgptSubscriptionActiveStart: FlexibleDateValue?
    let chatgptSubscriptionActiveUntil: FlexibleDateValue?

    enum CodingKeys: String, CodingKey {
        case chatgptAccountID = "chatgpt_account_id"
        case planType = "plan_type"
        case chatgptSubscriptionActiveStart = "chatgpt_subscription_active_start"
        case chatgptSubscriptionActiveUntil = "chatgpt_subscription_active_until"
    }
}

struct AuthFileModelsResponse: Decodable {
    let models: [AccountModelDTO]
}

struct AccountModelDTO: Decodable, Hashable, Identifiable {
    let id: String
    let displayName: String?
    let type: String?
    let ownedBy: String?

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case type
        case ownedBy = "owned_by"
    }
}

struct PatchAuthFileStatusRequest: Encodable {
    let name: String
    let disabled: Bool
}

struct PatchAuthFileFieldsRequest: Encodable {
    let name: String
    let priority: Int
}

struct ManagedAccount: Identifiable, Equatable {
    let id: String
    let authIndex: String?
    let name: String
    let provider: String
    let label: String?
    var status: String
    var statusMessage: String
    var disabled: Bool
    let unavailable: Bool
    let runtimeOnly: Bool
    let source: String
    let size: Int64?
    var success: Int64
    var failed: Int64
    var recentRequests: [RecentRequestBucketDTO]
    let email: String?
    let accountType: String?
    let account: String?
    let createdAt: Date?
    var updatedAt: Date?
    let lastRefresh: Date?
    let nextRetryAfter: Date?
    var priority: Int
    let note: String?
    let planType: String?
    let chatgptAccountID: String?
    let subscriptionStart: Date?
    let subscriptionEnd: Date?

    var isCodexLike: Bool {
        provider.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "codex"
    }

    init(dto: AuthFileDTO) {
        id = dto.id
        authIndex = dto.authIndex
        name = dto.name
        provider = (dto.provider ?? dto.type ?? "unknown").trimmingCharacters(in: .whitespacesAndNewlines)
        label = dto.label
        status = dto.status ?? "unknown"
        statusMessage = dto.statusMessage ?? ""
        disabled = dto.disabled ?? false
        unavailable = dto.unavailable ?? false
        runtimeOnly = dto.runtimeOnly ?? false
        source = dto.source ?? "memory"
        size = dto.size
        success = dto.success ?? 0
        failed = dto.failed ?? 0
        recentRequests = dto.recentRequests ?? []
        email = dto.email
        accountType = dto.accountType
        account = dto.account
        createdAt = dto.createdAt
        updatedAt = dto.updatedAt
        lastRefresh = dto.lastRefresh
        nextRetryAfter = dto.nextRetryAfter
        priority = dto.priority ?? 0
        note = dto.note
        planType = dto.idToken?.planType?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        chatgptAccountID = dto.idToken?.chatgptAccountID?.trimmingCharacters(in: .whitespacesAndNewlines)
        subscriptionStart = dto.idToken?.chatgptSubscriptionActiveStart?.date
        subscriptionEnd = dto.idToken?.chatgptSubscriptionActiveUntil?.date
    }
}

struct APICallRequest: Encodable {
    let authIndex: String?
    let method: String
    let url: String
    let header: [String: String]
    let data: String?
}

struct APICallResponse: Decodable {
    let statusCode: Int
    let header: [String: [String]]?
    let body: String

    enum CodingKeys: String, CodingKey {
        case statusCode = "status_code"
        case header
        case body
    }
}

struct UsageSnapshot: Equatable {
    let planType: String?
    let primaryUsedPercent: Double?
    let primaryResetSeconds: Double?
    let primaryResetAt: Date?
    let weeklyUsedPercent: Double?
    let weeklyResetSeconds: Double?
    let weeklyResetAt: Date?
    let creditsBalance: String?
    let hasCredits: Bool?
    let unlimitedCredits: Bool?
    let additionalRateLimits: [AdditionalRateLimit]

    var primaryProgress: Double? {
        normalizedProgress(from: primaryUsedPercent)
    }

    var weeklyProgress: Double? {
        normalizedProgress(from: weeklyUsedPercent)
    }

    var primaryRemainingPercent: Double? {
        remainingPercent(from: primaryUsedPercent)
    }

    var weeklyRemainingPercent: Double? {
        remainingPercent(from: weeklyUsedPercent)
    }

    var primaryRemainingProgress: Double? {
        guard let primaryRemainingPercent else { return nil }
        return max(0, min(1, primaryRemainingPercent / 100))
    }

    var weeklyRemainingProgress: Double? {
        guard let weeklyRemainingPercent else { return nil }
        return max(0, min(1, weeklyRemainingPercent / 100))
    }

    private func normalizedProgress(from usedPercent: Double?) -> Double? {
        guard let usedPercent else { return nil }
        return max(0, min(1, usedPercent / 100))
    }

    private func remainingPercent(from usedPercent: Double?) -> Double? {
        guard let usedPercent else { return nil }
        return max(0, min(100, 100 - usedPercent))
    }
}

struct AdditionalRateLimit: Equatable, Hashable {
    let name: String
    let primaryUsedPercent: Double?
    let primaryResetSeconds: Double?
    let primaryResetAt: Date?
    let weeklyUsedPercent: Double?
    let weeklyResetSeconds: Double?
    let weeklyResetAt: Date?

    var primaryRemainingPercent: Double? {
        remainingPercent(from: primaryUsedPercent)
    }

    var weeklyRemainingPercent: Double? {
        remainingPercent(from: weeklyUsedPercent)
    }

    var primaryRemainingProgress: Double? {
        guard let primaryRemainingPercent else { return nil }
        return max(0, min(1, primaryRemainingPercent / 100))
    }

    var weeklyRemainingProgress: Double? {
        guard let weeklyRemainingPercent else { return nil }
        return max(0, min(1, weeklyRemainingPercent / 100))
    }

    private func remainingPercent(from usedPercent: Double?) -> Double? {
        guard let usedPercent else { return nil }
        return max(0, min(100, 100 - usedPercent))
    }
}

enum UsageParser {
    static func parse(_ body: String) -> UsageSnapshot? {
        guard let data = body.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }

        let planType = string(in: json, path: ["plan_type"])
        let primaryUsedPercent = number(in: json, path: ["rate_limit", "primary_window", "used_percent"])
        let primaryResetSeconds = number(in: json, path: ["rate_limit", "primary_window", "reset_after_seconds"])
        let primaryResetAt = dateFromEpoch(number(in: json, path: ["rate_limit", "primary_window", "reset_at"]))
        let weeklyUsedPercent = number(in: json, path: ["rate_limit", "secondary_window", "used_percent"])
        let weeklyResetSeconds = number(in: json, path: ["rate_limit", "secondary_window", "reset_after_seconds"])
        let weeklyResetAt = dateFromEpoch(number(in: json, path: ["rate_limit", "secondary_window", "reset_at"]))
        let creditsBalance = string(in: json, path: ["credits", "balance"])
        let hasCredits = bool(in: json, path: ["credits", "has_credits"])
        let unlimitedCredits = bool(in: json, path: ["credits", "unlimited"])
        let additionalRateLimits = parseAdditionalRateLimits(json["additional_rate_limits"])

        guard primaryUsedPercent != nil || weeklyUsedPercent != nil || !additionalRateLimits.isEmpty else {
            return nil
        }

        return UsageSnapshot(
            planType: planType,
            primaryUsedPercent: primaryUsedPercent,
            primaryResetSeconds: primaryResetSeconds,
            primaryResetAt: primaryResetAt,
            weeklyUsedPercent: weeklyUsedPercent,
            weeklyResetSeconds: weeklyResetSeconds,
            weeklyResetAt: weeklyResetAt,
            creditsBalance: creditsBalance,
            hasCredits: hasCredits,
            unlimitedCredits: unlimitedCredits,
            additionalRateLimits: additionalRateLimits
        )
    }

    static func resetText(seconds: Double?) -> String {
        guard let seconds else { return "Reset unavailable" }
        let rounded = max(0, Int(seconds.rounded()))
        let days = rounded / 86_400
        let hours = (rounded % 86_400) / 3_600
        let minutes = (rounded % 3_600) / 60

        if days > 0 {
            return "Resets in \(days)d \(hours)h"
        }
        if hours > 0 {
            return "Resets in \(hours)h \(minutes)m"
        }
        if minutes > 0 {
            return "Resets in \(minutes)m"
        }
        return "Resets soon"
    }

    private static func parseAdditionalRateLimits(_ value: Any?) -> [AdditionalRateLimit] {
        guard let items = value as? [[String: Any]] else {
            return []
        }
        return items.compactMap { item in
            let name = string(in: item, path: ["limit_name"]) ?? string(in: item, path: ["metered_feature"]) ?? "Additional limit"
            let primaryUsedPercent = number(in: item, path: ["rate_limit", "primary_window", "used_percent"])
            let primaryResetSeconds = number(in: item, path: ["rate_limit", "primary_window", "reset_after_seconds"])
            let primaryResetAt = dateFromEpoch(number(in: item, path: ["rate_limit", "primary_window", "reset_at"]))
            let weeklyUsedPercent = number(in: item, path: ["rate_limit", "secondary_window", "used_percent"])
            let weeklyResetSeconds = number(in: item, path: ["rate_limit", "secondary_window", "reset_after_seconds"])
            let weeklyResetAt = dateFromEpoch(number(in: item, path: ["rate_limit", "secondary_window", "reset_at"]))
            guard primaryUsedPercent != nil || weeklyUsedPercent != nil else {
                return nil
            }
            return AdditionalRateLimit(
                name: name,
                primaryUsedPercent: primaryUsedPercent,
                primaryResetSeconds: primaryResetSeconds,
                primaryResetAt: primaryResetAt,
                weeklyUsedPercent: weeklyUsedPercent,
                weeklyResetSeconds: weeklyResetSeconds,
                weeklyResetAt: weeklyResetAt
            )
        }
    }

    private static func dateFromEpoch(_ value: Double?) -> Date? {
        guard let value, value > 0 else { return nil }
        return Date(timeIntervalSince1970: value)
    }

    private static func string(in dictionary: [String: Any], path: [String]) -> String? {
        guard let value = value(in: dictionary, path: path) else { return nil }
        if let string = value as? String {
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let number = value as? NSNumber {
            return number.stringValue
        }
        return nil
    }

    private static func number(in dictionary: [String: Any], path: [String]) -> Double? {
        guard let value = value(in: dictionary, path: path) else { return nil }
        switch value {
        case let number as Double:
            return number
        case let number as Int:
            return Double(number)
        case let number as Int64:
            return Double(number)
        case let number as NSNumber:
            return number.doubleValue
        case let string as String:
            return Double(string.trimmingCharacters(in: .whitespacesAndNewlines))
        default:
            return nil
        }
    }

    private static func bool(in dictionary: [String: Any], path: [String]) -> Bool? {
        guard let value = value(in: dictionary, path: path) else { return nil }
        switch value {
        case let bool as Bool:
            return bool
        case let number as NSNumber:
            return number.boolValue
        case let string as String:
            return Bool(string.trimmingCharacters(in: .whitespacesAndNewlines))
        default:
            return nil
        }
    }

    private static func value(in dictionary: [String: Any], path: [String]) -> Any? {
        var current: Any = dictionary
        for component in path {
            guard let next = (current as? [String: Any])?[component] else {
                return nil
            }
            current = next
        }
        return current
    }
}
