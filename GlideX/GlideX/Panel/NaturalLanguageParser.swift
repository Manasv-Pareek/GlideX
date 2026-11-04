import Foundation

// MARK: - Parsed Result

/// All structured fields extracted from a single quick-add input string.
struct ParsedTaskInput {
    var title:        String       = ""
    var dueDate:      Date?        = nil
    var priority:     Priority     = .none
    var projectName:  String?      = nil
    var tagNames:     [String]     = []
}

// MARK: - Parser

/// Lightweight rule-based tokeniser for the quick-add bar.
///
/// **Supported tokens** (case-insensitive, any order):
/// | Pattern               | Meaning                   |
/// |-----------------------|---------------------------|
/// | `today`               | due = start of today      |
/// | `tomorrow`            | due = start of tomorrow   |
/// | `next week`           | due = +7 days             |
/// | `next month`          | due = +1 month            |
/// | `monday` … `sunday`   | due = next occurrence     |
/// | `high` / `p1` / `!!`  | priority = .high          |
/// | `medium` / `p2` / `!` | priority = .medium        |
/// | `low` / `p3`          | priority = .low           |
/// | `#Name`               | project lookup name       |
/// | `@name`               | tag lookup / create       |
///
/// All unrecognised tokens become the task title (joined with spaces).
///
/// Example:
/// ```
/// "Review PRs tomorrow high #Work @urgent"
/// → title: "Review PRs", due: tomorrow, priority: .high,
///   project: "Work", tags: ["urgent"]
/// ```
struct NaturalLanguageParser {

    static func parse(_ raw: String) -> ParsedTaskInput {
        var result    = ParsedTaskInput()
        let words     = raw.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        var remaining = [String]()
        var i         = 0

        while i < words.count {
            let word  = words[i]
            let lower = word.lowercased()

            // ── Date keywords ─────────────────────────────────────────────
            if lower == "today" {
                result.dueDate = .startOfToday; i += 1; continue
            }
            if lower == "tomorrow" {
                result.dueDate = Calendar.current.date(byAdding: .day, value: 1, to: .startOfToday)
                i += 1; continue
            }
            if lower == "next", i + 1 < words.count {
                switch words[i + 1].lowercased() {
                case "week":
                    result.dueDate = Calendar.current.date(byAdding: .weekOfYear, value: 1, to: .now)
                    i += 2; continue
                case "month":
                    result.dueDate = Calendar.current.date(byAdding: .month, value: 1, to: .now)
                    i += 2; continue
                default: break
                }
            }
            if let wd = nextWeekdayDate(matching: lower) {
                result.dueDate = wd; i += 1; continue
            }

            // ── Priority keywords ─────────────────────────────────────────
            if ["high", "p1", "!!"].contains(lower) {
                result.priority = .high;   i += 1; continue
            }
            if ["medium", "p2", "!"].contains(lower) {
                result.priority = .medium; i += 1; continue
            }
            if ["low", "p3"].contains(lower) {
                result.priority = .low;    i += 1; continue
            }

            // ── Project prefix (#Name) ────────────────────────────────────
            if word.hasPrefix("#"), word.count > 1 {
                result.projectName = String(word.dropFirst())
                i += 1; continue
            }

            // ── Tag prefix (@name) ────────────────────────────────────────
            if word.hasPrefix("@"), word.count > 1 {
                result.tagNames.append(String(word.dropFirst()))
                i += 1; continue
            }

            remaining.append(word)
            i += 1
        }

        result.title = remaining.joined(separator: " ").trimmingCharacters(in: .whitespaces)
        return result
    }

    // MARK: - Weekday Lookup

    /// Returns the next future occurrence of the named weekday, or nil if unrecognised.
    private static func nextWeekdayDate(matching name: String) -> Date? {
        let symbols = Calendar.current.weekdaySymbols.map { $0.lowercased() }
        guard let target = symbols.firstIndex(of: name).map({ $0 + 1 }) else { return nil }
        let cal      = Calendar.current
        let today    = cal.component(.weekday, from: .now)
        var ahead    = target - today
        if ahead <= 0 { ahead += 7 }
        return cal.date(byAdding: .day, value: ahead, to: .startOfToday)
    }
}

// MARK: - Date Helper

private extension Date {
    static var startOfToday: Date {
        Calendar.current.startOfDay(for: .now)
    }
}
