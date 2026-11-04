import Foundation

// MARK: - CommandFilter

/// The subset of tasks a command operates on.
enum CommandFilter: Equatable {
    case all
    case project(String)
    case tag(String)
    case priority(Priority)
    case smartList(PanelSmartListKind)

    /// Human-readable scope label for previews.
    var label: String {
        switch self {
        case .all:                 return "all tasks"
        case .project(let n):      return "#\(n) tasks"
        case .tag(let n):          return "@\(n) tasks"
        case .priority(let p):     return "\(p.label.lowercased()) priority tasks"
        case .smartList(let k):    return k.label
        }
    }

    /// SF Symbol that represents this filter in the UI.
    var icon: String {
        switch self {
        case .all:                 return "square.stack.3d.up"
        case .project:             return "folder"
        case .tag:                 return "tag"
        case .priority(let p):     return p.sfSymbol
        case .smartList(let k):    return k.icon
        }
    }
}

// MARK: - PanelSmartListKind

/// Named task groupings usable as command filters (mirrors panel section names).
/// Named with a `Panel` prefix to avoid colliding with the existing `SmartList` enum.
enum PanelSmartListKind: String, Equatable {
    case today, overdue, unplanned, scheduled, pinned

    var label: String {
        switch self {
        case .today:     return "today's tasks"
        case .overdue:   return "overdue tasks"
        case .unplanned: return "unplanned tasks"
        case .scheduled: return "scheduled tasks"
        case .pinned:    return "pinned tasks"
        }
    }

    var icon: String {
        switch self {
        case .today:     return "sun.max.fill"
        case .overdue:   return "exclamationmark.triangle.fill"
        case .unplanned: return "circle.dashed"
        case .scheduled: return "calendar"
        case .pinned:    return "pin.fill"
        }
    }
}

// MARK: - ParsedCommand

enum ParsedCommand {
    case addTask(ParsedTaskInput)               // fall through to normal task creation
    case markDone(filter: CommandFilter)
    case reschedule(filter: CommandFilter, to: Date)
    case setPriority(filter: CommandFilter, priority: Priority)
    case clearCompleted
    case show(filter: CommandFilter)
    case unknownCommand(hint: String)           // looks like a command but couldn't parse

    var isCommand: Bool {
        if case .addTask = self { return false }
        return true
    }
}

// MARK: - CommandParser

struct CommandParser {

    // MARK: - Public API

    /// Classifies `raw` as either a command or a plain task-add input.
    ///
    /// Classification rule: the first word must be a recognised command verb
    /// AND the input must contain at least two words. Single-word inputs that
    /// happen to be verbs are treated as task titles.
    static func parse(_ raw: String) -> ParsedCommand {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return .addTask(.init()) }

        let words = trimmed.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        guard words.count >= 2, let verb = words.first?.lowercased() else {
            return .addTask(NaturalLanguageParser.parse(raw))
        }

        switch verb {
        case "mark", "complete", "done", "finish", "close":
            return parseMarkDone(words: words)

        case "move", "reschedule", "push", "snooze", "defer":
            return parseReschedule(words: words)

        case "set", "make", "change", "prioritise", "prioritize":
            return parseSetPriority(words: words)

        case "clear", "delete", "remove", "purge":
            if containsAny(words, ["completed", "done", "finished", "complete"]) {
                return .clearCompleted
            }
            return .addTask(NaturalLanguageParser.parse(raw))

        case "show", "find", "filter", "list", "view":
            return parseShow(words: words)

        default:
            return .addTask(NaturalLanguageParser.parse(raw))
        }
    }

    // MARK: - Mark Done

    private static func parseMarkDone(words: [String]) -> ParsedCommand {
        // "mark [filter] done/complete/all"
        // Strip the verb and trailing completion-synonyms; what remains is the filter.
        let rest = Array(words.dropFirst())
            .filter { !["done", "complete", "completed", "as", "finish", "finished"].contains($0.lowercased()) }
        let filter = extractFilter(from: rest) ?? .all
        return .markDone(filter: filter)
    }

    // MARK: - Reschedule

    private static func parseReschedule(words: [String]) -> ParsedCommand {
        // "move [filter] to [date]"  or  "reschedule [filter] to [date]"
        let rest = Array(words.dropFirst())

        if let toIndex = rest.firstIndex(where: { $0.lowercased() == "to" }) {
            let filterWords = Array(rest[rest.startIndex ..< toIndex])
            let dateWords   = Array(rest[(toIndex + 1)...])
            let filter      = extractFilter(from: filterWords) ?? .all
            if let date = extractDate(from: dateWords) {
                return .reschedule(filter: filter, to: date)
            }
            return .unknownCommand(hint: "Couldn't understand the date. Try: today, tomorrow, next week, friday…")
        }

        // No "to" separator — try treating the tail as a date with implicit filter = all
        if let date = extractDate(from: rest) {
            return .reschedule(filter: .all, to: date)
        }
        return .unknownCommand(hint: "Try: move #Project to next week")
    }

    // MARK: - Set Priority

    private static func parseSetPriority(words: [String]) -> ParsedCommand {
        // "set [filter] [to] [priority]"
        let rest = Array(words.dropFirst())
        guard let priority = extractPriority(from: rest) else {
            return .unknownCommand(hint: "Specify a priority: high, medium, low")
        }
        // Strip priority and noise words to isolate the filter
        let noise: Set<String> = ["to", "high", "medium", "low", "p1", "p2", "p3",
                                  "priority", "!!", "!"]
        let filterWords = rest.filter { !noise.contains($0.lowercased()) }
        let filter = extractFilter(from: filterWords) ?? .all
        return .setPriority(filter: filter, priority: priority)
    }

    // MARK: - Show

    private static func parseShow(words: [String]) -> ParsedCommand {
        let rest = Array(words.dropFirst())
        let filter = extractFilter(from: rest) ?? .all
        return .show(filter: filter)
    }

    // MARK: - Filter Extraction

    static func extractFilter(from words: [String]) -> CommandFilter? {
        for word in words {
            let lower = word.lowercased()

            if word.hasPrefix("#"), word.count > 1 {
                return .project(String(word.dropFirst()))
            }
            if word.hasPrefix("@"), word.count > 1 {
                return .tag(String(word.dropFirst()))
            }
            if let kind = PanelSmartListKind(rawValue: lower) {
                return .smartList(kind)
            }
            if let p = priorityFromWord(lower), p != .none {
                return .priority(p)
            }
            if ["all", "every", "everything"].contains(lower) {
                return .all
            }
        }
        return nil
    }

    // MARK: - Date Extraction (delegates to NLP parser)

    static func extractDate(from words: [String]) -> Date? {
        let joined = words.joined(separator: " ")
        return NaturalLanguageParser.parse(joined).dueDate
    }

    // MARK: - Priority Extraction

    static func extractPriority(from words: [String]) -> Priority? {
        for word in words {
            if let p = priorityFromWord(word.lowercased()), p != .none { return p }
        }
        return nil
    }

    // MARK: - Helpers

    private static func priorityFromWord(_ w: String) -> Priority? {
        switch w {
        case "high",   "p1", "!!": return .high
        case "medium", "p2", "!":  return .medium
        case "low",    "p3":       return .low
        default:                   return nil
        }
    }

    private static func containsAny(_ words: [String], _ targets: [String]) -> Bool {
        words.contains { targets.contains($0.lowercased()) }
    }
}
