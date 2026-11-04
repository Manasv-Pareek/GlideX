import Foundation
import EventKit
import OSLog

/// Detects upcoming meetings and finds related Glide tasks via keyword matching.
///
/// Called from `BadgeScheduler.tick()` on every 5-minute heartbeat.
/// Returns a `MeetingTrigger` describing whether a meeting is imminent (≤5 min)
/// or upcoming (6–30 min), along with a related-task count derived from
/// keyword overlap between the meeting title and each task's title, project, and tags.
///
/// **Keyword matching:** common meeting words ("sync", "review", "call", etc.) and
/// short stop-words are stripped before comparison, so only meaningful tokens
/// (≥3 chars) are matched. A task is "related" if any of its keywords intersect
/// with the meeting's keywords.
@MainActor
final class CalendarContextEngine {

    // MARK: - Singleton

    static let shared = CalendarContextEngine()
    private init() {}

    private let log = Logger(subsystem: "com.glide.app", category: "CalendarContext")

    // MARK: - Trigger

    enum MeetingTrigger {
        case none
        /// Meeting starts in 6–30 minutes.
        case upcoming(event: EKEvent, minutesAway: Int, relatedCount: Int)
        /// Meeting starts in 0–5 minutes.
        case imminent(event: EKEvent, minutesAway: Int, relatedCount: Int)
    }

    // MARK: - Evaluate

    /// Returns the most urgent `MeetingTrigger` for the next event within 30 min.
    /// Pass `CalendarManager.shared.upcomingEvents` and today's incomplete tasks.
    func evaluate(events: [EKEvent], tasks: [GlideTask]) -> MeetingTrigger {
        let now      = Date.now
        let lookahead = now.addingTimeInterval(30 * 60)

        // Find the soonest event that hasn't started yet and is within 30 min
        guard let next = events
            .filter({ $0.startDate > now && $0.startDate <= lookahead })
            .min(by: { $0.startDate < $1.startDate })
        else {
            return .none
        }

        let minutes = max(0, Int(next.startDate.timeIntervalSince(now) / 60))
        let count   = relatedCount(for: next, in: tasks)

        log.debug("Meeting trigger — '\(next.title ?? "")' in \(minutes) min, \(count) related tasks")

        return minutes <= 5
            ? .imminent(event: next, minutesAway: minutes, relatedCount: count)
            : .upcoming(event: next, minutesAway: minutes, relatedCount: count)
    }

    // MARK: - Keyword Matching

    /// Number of tasks whose keywords intersect with the event's keywords.
    func relatedCount(for event: EKEvent, in tasks: [GlideTask]) -> Int {
        let meetingWords = keywords(from: event.title ?? "")
        guard !meetingWords.isEmpty else { return 0 }
        return tasks.filter { !taskKeywords($0).isDisjoint(with: meetingWords) }.count
    }

    /// Tokens from a task's title, project name, and tag names combined.
    private func taskKeywords(_ task: GlideTask) -> Set<String> {
        var words = keywords(from: task.title)
        if let proj = task.project { words.formUnion(keywords(from: proj.name)) }
        for tag in task.tags      { words.formUnion(keywords(from: tag.name))   }
        return words
    }

    /// Lowercase, punctuation-stripped tokens of ≥3 chars, with stop-words removed.
    private func keywords(from string: String) -> Set<String> {
        let stops: Set<String> = [
            // Meeting meta-words
            "meeting", "call", "sync", "standup", "stand", "review", "catchup",
            "catch", "chat", "session", "discussion", "huddle", "checkin", "check",
            // Common English stop-words
            "with", "and", "the", "for", "from", "into", "onto", "upon",
            "a", "an", "in", "on", "at", "to", "of", "is", "it", "be",
            "as", "by", "we", "our", "my", "your", "its", "this", "that",
        ]

        let separators = CharacterSet.whitespacesAndNewlines
            .union(.init(charactersIn: ",.:;()-–—[]{}|/\\"))

        return Set(
            string
                .lowercased()
                .components(separatedBy: separators)
                .map { $0.trimmingCharacters(in: .punctuationCharacters) }
                .filter { $0.count >= 3 && !stops.contains($0) }
        )
    }
}
