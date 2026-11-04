import EventKit
import Foundation

// MARK: - Result

/// All meeting-related URLs extracted from an EKEvent.
struct MeetingJoinLinks {
    /// Video conferencing join URL (Zoom, Meet, Teams, Webex, etc.).
    var joinURL:    URL?
    /// Google Calendar "Going" RSVP URL (opens browser to accept).
    var acceptURL:  URL?
    /// Google Calendar "Not going" RSVP URL.
    var declineURL: URL?
    /// Google Calendar "Maybe" RSVP URL.
    var maybeURL:   URL?

    var hasJoin: Bool  { joinURL != nil }
    var hasRSVP: Bool  { acceptURL != nil || declineURL != nil || maybeURL != nil }
}

// MARK: - Extractor

/// Scans an EKEvent's URL and notes for video conferencing join links
/// and Google Calendar RSVP URLs.
///
/// **Join links** — matched via regex against known provider patterns:
/// Zoom, Google Meet, Microsoft Teams, Webex, GoToMeeting.
///
/// **RSVP links** — Google Calendar embeds RSVP links in the `DESCRIPTION`
/// field of ICS data, which EventKit exposes as `EKEvent.notes`. They appear
/// in the format:
/// ```
/// Going (https://www.google.com/calendar/event?action=RESPOND&...&rst=1)
/// Not going (https://www.google.com/calendar/event?action=RESPOND&...&rst=2)
/// Maybe (https://www.google.com/calendar/event?action=RESPOND&...&rst=3)
/// ```
enum MeetingJoinLinkExtractor {

    // MARK: - Public API

    static func extract(from event: EKEvent) -> MeetingJoinLinks {
        var links = MeetingJoinLinks()
        let notes = event.notes ?? ""

        // Join URL: prefer event.url if it's a conferencing link, then scan notes.
        if let url = event.url, isConferencingURL(url.absoluteString) {
            links.joinURL = url
        } else {
            links.joinURL = firstConferencingURL(in: notes)
        }

        // RSVP URLs from Google Calendar DESCRIPTION block.
        extractRSVP(from: notes, into: &links)

        return links
    }

    // MARK: - Conferencing URL Detection

    /// Returns true if the URL string matches a known video conferencing domain.
    static func isConferencingURL(_ string: String) -> Bool {
        conferencingPatterns.contains { pattern in
            matches(string, pattern: pattern)
        }
    }

    // MARK: - Private Patterns

    /// Regex patterns for video conferencing join links.
    private static let conferencingPatterns: [String] = [
        #"https://[\w.-]*zoom\.us/j/[\w?=&%+.-]+"#,
        #"https://meet\.google\.com/[a-z]{3}-[a-z]{4}-[a-z]{3}[^\s]*"#,
        #"https://teams\.microsoft\.com/l/meetup-join/[^\s]+"#,
        #"https://[\w.-]*webex\.com/meet/[^\s]+"#,
        #"https://[\w.-]*webex\.com/join/[^\s]+"#,
        #"https://[\w.-]*gotomeeting\.com/join/\w+"#,
        #"https://[\w.-]*bluejeans\.com/\d+"#,
    ]

    /// Google Calendar RSVP block pattern.
    /// Captures: (1) label — "Going" / "Not going" / "Maybe",
    ///           (2) full RSVP URL.
    private static let rsvpPattern =
        #"(Going|Not going|Maybe)\s*[(<]\s*(https://www\.google\.com/calendar/event\?[^\s)>]+)"#

    // MARK: - Helpers

    private static func firstConferencingURL(in text: String) -> URL? {
        for pattern in conferencingPatterns {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(
                      in: text,
                      range: NSRange(text.startIndex..., in: text)
                  ),
                  let range = Range(match.range, in: text)
            else { continue }
            return URL(string: String(text[range]))
        }
        return nil
    }

    private static func extractRSVP(from text: String, into links: inout MeetingJoinLinks) {
        guard let regex = try? NSRegularExpression(
            pattern: rsvpPattern,
            options: .caseInsensitive
        ) else { return }

        let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
        for match in matches {
            guard match.numberOfRanges >= 3,
                  let labelRange = Range(match.range(at: 1), in: text),
                  let urlRange   = Range(match.range(at: 2), in: text)
            else { continue }

            let label = String(text[labelRange]).lowercased()
            let url   = URL(string: String(text[urlRange]))

            switch label {
            case "going":     links.acceptURL  = url
            case "not going": links.declineURL = url
            case "maybe":     links.maybeURL   = url
            default:          break
            }
        }
    }

    private static func matches(_ string: String, pattern: String) -> Bool {
        (try? NSRegularExpression(pattern: pattern))?
            .firstMatch(in: string, range: NSRange(string.startIndex..., in: string)) != nil
    }
}

// MARK: - EKEvent Convenience

extension EKEvent {

    /// True if the current user is an attendee who hasn't yet responded.
    var needsRSVP: Bool {
        attendees?.first(where: { $0.isCurrentUser })?.participantStatus == .pending
    }

    /// The organiser's display name, falling back to email address.
    var organiserName: String? {
        organizer?.name
    }
}
