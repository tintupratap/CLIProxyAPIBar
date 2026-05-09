import Foundation

struct FlexibleDateValue: Decodable, Hashable {
    let rawValue: String
    let date: Date?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if let text = try? container.decode(String.self) {
            rawValue = text
            date = FlexibleDateValue.parse(text)
            return
        }

        if let seconds = try? container.decode(Double.self) {
            rawValue = String(seconds)
            date = FlexibleDateValue.parse(seconds)
            return
        }

        if let seconds = try? container.decode(Int.self) {
            rawValue = String(seconds)
            date = FlexibleDateValue.parse(Double(seconds))
            return
        }

        if container.decodeNil() {
            rawValue = ""
            date = nil
            return
        }

        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported date value")
    }

    private static func parse(_ text: String) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }

        if let seconds = Double(trimmed) {
            return parse(seconds)
        }

        for formatter in formatters {
            if let date = formatter.date(from: trimmed) {
                return date
            }
        }

        return makeFullISO8601Formatter().date(from: trimmed) ?? makeFallbackISO8601Formatter().date(from: trimmed)
    }

    private static func parse(_ seconds: Double) -> Date? {
        guard seconds.isFinite else {
            return nil
        }

        if seconds > 10_000_000_000 {
            return Date(timeIntervalSince1970: seconds / 1_000)
        }

        return Date(timeIntervalSince1970: seconds)
    }

    private static let formatters: [DateFormatter] = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)

        let formats = [
            "yyyy-MM-dd'T'HH:mm:ss.SSSXXXXX",
            "yyyy-MM-dd'T'HH:mm:ssXXXXX",
            "yyyy-MM-dd HH:mm:ssXXXXX",
            "yyyy-MM-dd"
        ]

        return formats.map {
            let copy = DateFormatter()
            copy.locale = formatter.locale
            copy.timeZone = formatter.timeZone
            copy.dateFormat = $0
            return copy
        }
    }()
}

private func makeFullISO8601Formatter() -> ISO8601DateFormatter {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter
}

private func makeFallbackISO8601Formatter() -> ISO8601DateFormatter {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    return formatter
}

extension JSONDecoder.DateDecodingStrategy {
    static let cliProxyAPIDates = custom { decoder in
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)

        if let date = makeFullISO8601Formatter().date(from: value) ?? makeFallbackISO8601Formatter().date(from: value) {
            return date
        }

        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported date format: \(value)")
    }
}
