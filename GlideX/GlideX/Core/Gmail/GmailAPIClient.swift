import Foundation

/// Thin REST wrapper around the Gmail API v1.
///
/// Every call goes through `GmailAuthManager.shared.validAccessToken()` which
/// transparently refreshes the token if it is within 60 s of expiry.
struct GmailAPIClient {

    private static let base = "https://gmail.googleapis.com/gmail/v1/users/me"

    // MARK: - List

    /// Returns thread stubs matching a Gmail search query.
    static func listThreads(query: String, maxResults: Int = 20) async throws -> [ThreadStub] {
        var c = URLComponents(string: "\(base)/threads")!
        c.queryItems = [
            .init(name: "q",          value: query),
            .init(name: "maxResults", value: String(maxResults)),
        ]
        let data = try await get(url: c.url!)
        return (try JSONDecoder().decode(ThreadListResponse.self, from: data)).threads ?? []
    }

    // MARK: - Get

    /// Fetches a single thread with Subject, From, and Date headers plus body snippet.
    static func getThread(_ id: String) async throws -> GmailThread {
        let url = URL(string: "\(base)/threads/\(id)?format=metadata&metadataHeaders=Subject,From,Date")!
        let data = try await get(url: url)
        return try JSONDecoder().decode(GmailThread.self, from: data)
    }

    // MARK: - Modify

    /// Adds or removes labels on a single message (e.g. remove STARRED when importing as task).
    static func modifyMessage(
        _ messageId: String,
        addLabels:    [String] = [],
        removeLabels: [String] = []
    ) async throws {
        let url = URL(string: "\(base)/messages/\(messageId)/modify")!
        let body: [String: [String]] = [
            "addLabelIds":    addLabels,
            "removeLabelIds": removeLabels,
        ]
        _ = try await post(url: url, body: try JSONEncoder().encode(body))
    }

    // MARK: - Deep link

    /// Returns the web URL that opens a specific Gmail thread in the default browser.
    static func threadURL(_ threadId: String) -> URL? {
        URL(string: "https://mail.google.com/mail/#inbox/\(threadId)")
    }

    // MARK: - HTTP helpers

    private static func get(url: URL) async throws -> Data {
        var req = URLRequest(url: url)
        req.setValue("Bearer \(try await GmailAuthManager.shared.validAccessToken())",
                     forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: req)
        try checkHTTP(response, data: data)
        return data
    }

    private static func post(url: URL, body: Data) async throws -> Data {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(try await GmailAuthManager.shared.validAccessToken())",
                     forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = body
        let (data, response) = try await URLSession.shared.data(for: req)
        try checkHTTP(response, data: data)
        return data
    }

    private static func checkHTTP(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode)
        else {
            let msg = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw GmailAPIError.httpError(msg)
        }
    }
}

// MARK: - Response models

struct ThreadStub: Decodable {
    let id:      String
    let snippet: String?
}

struct ThreadListResponse: Decodable {
    let threads: [ThreadStub]?
}

struct GmailThread: Decodable, Identifiable {
    let id:       String
    let snippet:  String?
    let messages: [GmailMessage]?

    /// Convenience — first message carries the original Subject/From headers.
    var firstMessage: GmailMessage? { messages?.first }
    var subject:      String?        { firstMessage?.subject }
    var from:         String?        { firstMessage?.from }
}

struct GmailMessage: Decodable {
    let id:       String
    let threadId: String?
    let snippet:  String?
    let payload:  MessagePayload?

    var subject: String? { header("Subject") }
    var from:    String? { header("From") }
    var date:    String? { header("Date") }

    private func header(_ name: String) -> String? {
        payload?.headers?.first { $0.name.lowercased() == name.lowercased() }?.value
    }
}

struct MessagePayload: Decodable {
    let headers: [MessageHeader]?
}

struct MessageHeader: Decodable {
    let name:  String
    let value: String
}

// MARK: - Errors

enum GmailAPIError: LocalizedError {
    case httpError(String)

    var errorDescription: String? {
        switch self {
        case .httpError(let msg): return "Gmail API error: \(msg)"
        }
    }
}
