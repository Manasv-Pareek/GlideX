import SwiftUI
import EventKit
import AppKit

/// Collapsible panel section showing calendar events that need an RSVP response.
///
/// An event qualifies when the current user is an attendee whose
/// `participantStatus` is `.pending` (i.e. hasn't accepted or declined yet).
/// Events are filtered to the next 7 days to avoid surfacing stale invites.
///
/// Each row shows:
/// - Event title and time
/// - Organiser name
/// - Inline Accept / Maybe / Decline buttons
/// - A "Join" chip if a conferencing URL is available
///
/// Tapping Accept / Maybe / Decline opens the corresponding Google Calendar
/// RSVP URL in the default browser. If no RSVP URL is embedded in the event
/// notes, the button falls back to opening Calendar.app.
struct RSVPSection: View {

    @ObservedObject private var calendar = CalendarManager.shared
    @State private var isExpanded = true

    private var rsvpEvents: [EKEvent] {
        let cutoff = Calendar.current.date(byAdding: .day, value: 7, to: .now)!
        return calendar.upcomingEvents.filter {
            $0.needsRSVP && $0.startDate > .now && $0.startDate <= cutoff
        }
    }

    var body: some View {
        if !rsvpEvents.isEmpty {
            VStack(spacing: 0) {
                sectionHeader
                if isExpanded {
                    ForEach(rsvpEvents, id: \.eventIdentifier) { event in
                        RSVPEventRow(event: event)
                        Divider()
                            .padding(.leading, 14)
                    }
                }
            }
        }
    }

    // MARK: - Header

    private var sectionHeader: some View {
        Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                isExpanded.toggle()
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .animation(.spring(response: 0.28), value: isExpanded)

                Text("NEEDS RESPONSE")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .kerning(0.5)

                // Badge count
                Text("\(rsvpEvents.count)")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Color.orange, in: Capsule())

                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(.regularMaterial)
    }
}

// MARK: - Event Row

private struct RSVPEventRow: View {

    let event: EKEvent

    @State private var responded: RSVPResponse? = nil

    private var links: MeetingJoinLinks { MeetingJoinLinkExtractor.extract(from: event) }
    private var calColor: Color { Color(cgColor: event.calendar.cgColor) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Title row
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(calColor)
                    .frame(width: 3, height: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(event.title ?? "Meeting")
                        .font(.callout.weight(.medium))
                        .lineLimit(1)

                    HStack(spacing: 4) {
                        Text(event.startDate, style: .date)
                        Text("·")
                        Text(event.startDate, style: .time)
                        Text("–")
                        Text(event.endDate, style: .time)
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                    if let organiser = event.organiserName {
                        Text("from \(organiser)")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }

                Spacer()

                // Join chip — visible when a conferencing URL is found
                if links.hasJoin, let joinURL = links.joinURL {
                    Button {
                        NSWorkspace.shared.open(joinURL)
                    } label: {
                        Label("Join", systemImage: "video.fill")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.blue.opacity(0.15), in: Capsule())
                            .foregroundStyle(.blue)
                    }
                    .buttonStyle(.plain)
                }
            }

            // RSVP buttons or confirmation
            if let response = responded {
                respondedBadge(response)
            } else {
                rsvpButtons
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: - RSVP Buttons

    private var rsvpButtons: some View {
        HStack(spacing: 6) {
            RSVPButton(
                label: "Accept",
                icon:  "checkmark",
                color: .green,
                action: { respond(.accepted, url: links.acceptURL) }
            )
            RSVPButton(
                label: "Maybe",
                icon:  "questionmark",
                color: .orange,
                action: { respond(.tentative, url: links.maybeURL) }
            )
            RSVPButton(
                label: "Decline",
                icon:  "xmark",
                color: .red,
                action: { respond(.declined, url: links.declineURL) }
            )
        }
    }

    // MARK: - Responded State

    private func respondedBadge(_ response: RSVPResponse) -> some View {
        HStack(spacing: 4) {
            Image(systemName: response.icon)
                .font(.caption.weight(.bold))
            Text(response.label)
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(response.color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(response.color.opacity(0.12), in: Capsule())
    }

    // MARK: - Action

    private func respond(_ response: RSVPResponse, url: URL?) {
        withAnimation(.spring(response: 0.3)) { responded = response }
        if let url {
            NSWorkspace.shared.open(url)
        } else {
            // Fallback: open Calendar.app
            NSWorkspace.shared.open(URL(string: "x-apple-calendar://")!)
        }
    }
}

// MARK: - RSVP Button

private struct RSVPButton: View {
    let label:  String
    let icon:   String
    let color:  Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .bold))
                Text(label)
                    .font(.caption.weight(.medium))
            }
            .foregroundStyle(color)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(color.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Response Model

private enum RSVPResponse {
    case accepted, tentative, declined

    var label: String {
        switch self {
        case .accepted:  return "Accepted"
        case .tentative: return "Maybe"
        case .declined:  return "Declined"
        }
    }

    var icon: String {
        switch self {
        case .accepted:  return "checkmark"
        case .tentative: return "questionmark"
        case .declined:  return "xmark"
        }
    }

    var color: Color {
        switch self {
        case .accepted:  return .green
        case .tentative: return .orange
        case .declined:  return .red
        }
    }
}
