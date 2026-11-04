import Foundation

/// Converts Gmail threads into task inputs, running body snippets through
/// the existing `NaturalLanguageParser` to extract dates and priorities.
struct GmailTaskImporter {

    // MARK: - Single import

    /// Fetches `threadId` from the API and returns a ready-to-insert result.
    static func importThread(_ threadId: String) async throws -> GmailImportResult {
        let thread = try await GmailAPIClient.getThread(threadId)
        return convert(thread: thread)
    }

    // MARK: - Starred feed (for panel section)

    /// Returns the N most-recently starred threads, pre-converted to import results.
    /// Skips threads that cannot be fetched (network errors per thread are swallowed).
    static func fetchStarred(limit: Int = 8) async throws -> [GmailImportResult] {
        let stubs = try await GmailAPIClient.listThreads(query: "is:starred", maxResults: limit)
        var results: [GmailImportResult] = []
        for stub in stubs {
            if let thread = try? await GmailAPIClient.getThread(stub.id) {
                results.append(convert(thread: thread))
            }
        }
        return results
    }

    // MARK: - Conversion

    /// Converts a `GmailThread` to a `GmailImportResult`.
    static func convert(thread: GmailThread) -> GmailImportResult {
        let rawSubject = thread.subject ?? "Email task"
        let from       = thread.from    ?? ""
        let snippet    = thread.snippet ?? ""

        // Strip reply/forward prefixes so the task title reads cleanly
        let subject = rawSubject
            .replacingOccurrences(
                of: #"(?i)^(Re|Fwd|FW|RE|FWD):\s+"#,
                with: "",
                options: .regularExpression
            )
            .trimmingCharacters(in: .whitespaces)

        // Run the snippet through the NLP parser — picks up "by Friday", "high priority", etc.
        let nlp = NaturalLanguageParser.parse(snippet)

        var input      = ParsedTaskInput()
        input.title    = subject.isEmpty ? "Email task" : subject
        input.dueDate  = nlp.dueDate
        input.priority = nlp.priority

        return GmailImportResult(
            taskInput: input,
            threadId:  thread.id,
            sender:    displayName(from: from),
            snippet:   snippet
        )
    }

    // MARK: - Helpers

    /// "Jane Smith <jane@example.com>" → "Jane Smith"; bare address stays as-is.
    private static func displayName(from raw: String) -> String {
        if let lt = raw.firstIndex(of: "<") {
            return String(raw[..<lt]).trimmingCharacters(in: .whitespaces)
        }
        return raw.trimmingCharacters(in: .whitespaces)
    }
}

// MARK: - Import result

/// Everything needed to create a `GlideTask` from a Gmail thread.
struct GmailImportResult: Identifiable {
    var id:        String { threadId }
    var taskInput: ParsedTaskInput
    let threadId:  String
    let sender:    String      // display name only
    let snippet:   String      // raw body snippet for preview
}
