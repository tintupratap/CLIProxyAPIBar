import Foundation

struct ManagementCredentials: Equatable {
    let baseURL: URL
    let managementKey: String
}

enum ManagementAPIError: LocalizedError, Equatable {
    case missingConfiguration
    case invalidURL
    case server(String)
    case invalidResponse
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .missingConfiguration:
            return "Enter the CLIProxyAPI URL and management key."
        case .invalidURL:
            return "The CLIProxyAPI URL is invalid."
        case let .server(message):
            return message
        case .invalidResponse:
            return "CLIProxyAPI returned an unexpected response."
        case let .transport(message):
            return message
        }
    }
}

actor ManagementAPIClient {
    private let credentials: ManagementCredentials
    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(credentials: ManagementCredentials, session: URLSession = .shared) {
        self.credentials = credentials
        self.session = session

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .cliProxyAPIDates
        self.decoder = decoder

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        self.encoder = encoder
    }

    func fetchAuthFiles() async throws -> [ManagedAccount] {
        let response: AuthFilesResponse = try await send(path: "/v0/management/auth-files")
        return response.files.map(ManagedAccount.init(dto:))
    }

    func fetchModels(name: String) async throws -> [AccountModelDTO] {
        let response: AuthFileModelsResponse = try await send(
            path: "/v0/management/auth-files/models",
            queryItems: [URLQueryItem(name: "name", value: name)]
        )
        return response.models
    }

    func updateDisabled(name: String, disabled: Bool) async throws {
        _ = try await sendEmpty(path: "/v0/management/auth-files/status", method: "PATCH", body: PatchAuthFileStatusRequest(name: name, disabled: disabled))
    }

    func updatePriority(name: String, priority: Int) async throws {
        _ = try await sendEmpty(path: "/v0/management/auth-files/fields", method: "PATCH", body: PatchAuthFileFieldsRequest(name: name, priority: priority))
    }

    func fetchUsage(authIndex: String) async throws -> UsageSnapshot? {
        let response: APICallResponse = try await send(
            path: "/v0/management/api-call",
            method: "POST",
            body: APICallRequest(
                authIndex: authIndex,
                method: "GET",
                url: "https://chatgpt.com/backend-api/wham/usage",
                header: [
                    "Accept": "application/json",
                    "Authorization": "Bearer $TOKEN$",
                    "User-Agent": "CLIProxyAPIBar"
                ],
                data: nil
            )
        )

        guard (200 ..< 300).contains(response.statusCode) else {
            throw decodeUpstreamError(response: response)
        }
        return UsageParser.parse(response.body)
    }

    private func send<Response: Decodable>(path: String, method: String = "GET", queryItems: [URLQueryItem] = []) async throws -> Response {
        let request = try makeRequest(path: path, method: method, queryItems: queryItems)
        let (data, response) = try await perform(request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ManagementAPIError.invalidResponse
        }
        guard (200 ..< 300).contains(httpResponse.statusCode) else {
            throw try decodeError(data: data, statusCode: httpResponse.statusCode)
        }
        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw ManagementAPIError.transport("Failed to decode CLIProxyAPI response.")
        }
    }

    private func send<Response: Decodable, Body: Encodable>(path: String, method: String, body: Body) async throws -> Response {
        var request = try makeRequest(path: path, method: method)
        request.httpBody = try encoder.encode(body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let (data, response) = try await perform(request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ManagementAPIError.invalidResponse
        }
        guard (200 ..< 300).contains(httpResponse.statusCode) else {
            throw try decodeError(data: data, statusCode: httpResponse.statusCode)
        }
        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw ManagementAPIError.transport("Failed to decode CLIProxyAPI response.")
        }
    }

    private func sendEmpty<Body: Encodable>(path: String, method: String, body: Body) async throws -> HTTPURLResponse {
        var request = try makeRequest(path: path, method: method)
        request.httpBody = try encoder.encode(body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let (data, response) = try await perform(request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ManagementAPIError.invalidResponse
        }
        guard (200 ..< 300).contains(httpResponse.statusCode) else {
            throw try decodeError(data: data, statusCode: httpResponse.statusCode)
        }
        return httpResponse
    }

    private func makeRequest(path: String, method: String, queryItems: [URLQueryItem] = []) throws -> URLRequest {
        guard var components = URLComponents(url: credentials.baseURL, resolvingAgainstBaseURL: false) else {
            throw ManagementAPIError.invalidURL
        }
        components.path = normalizedPath(basePath: components.path, requestPath: path)
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        guard let url = components.url else {
            throw ManagementAPIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 8
        request.setValue("Bearer \(credentials.managementKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    private func perform(_ request: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await session.data(for: request)
        } catch {
            throw ManagementAPIError.transport(error.localizedDescription)
        }
    }

    private func decodeError(data: Data, statusCode: Int) throws -> ManagementAPIError {
        if let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let message = payload["error"] as? String,
           !message.isEmpty {
            return .server(message)
        }

        return .server("CLIProxyAPI request failed with status \(statusCode).")
    }

    private func decodeUpstreamError(response: APICallResponse) -> ManagementAPIError {
        if let data = response.body.data(using: .utf8),
           let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let message = payload["error"] as? String,
           !message.isEmpty {
            return .server(message)
        }
        let trimmed = response.body.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return .server(trimmed)
        }
        return .server("Upstream request failed with status \(response.statusCode).")
    }

    private func normalizedPath(basePath: String, requestPath: String) -> String {
        let sanitizedBase = basePath.hasSuffix("/") ? String(basePath.dropLast()) : basePath
        let sanitizedRequest = requestPath.hasPrefix("/") ? requestPath : "/\(requestPath)"
        if sanitizedBase.isEmpty || sanitizedBase == "/" {
            return sanitizedRequest
        }
        return sanitizedBase + sanitizedRequest
    }
}
