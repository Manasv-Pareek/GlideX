import SwiftUI
import EventKit
import AppKit

/// Collapsible section showing today's calendar events in the panel.
///
/// Drives from `CalendarManager.shared.upcomingEvents` (the shared 30-day
/// publisher) so it stays in sync with the main window without a separate fetch.
struct CalendarEventsSection: View {

    @ObservedObject private var calendar = CalendarManager.shared
    @State private var isExpanded = true

    private var todayEvents: [EKEvent] { calendar.events(on: .now) }

    var body: some View {
        Group {
            if !todayEvents.isEmpty {
                VStack(spacing: 0) {
                    sectionHeader
                    if isExpanded {
                        ForEach(todayEvents, id: \.eventIdentifier) { event in
                            CalendarEventRow(event: event)
                        }
                    }
                }
            }
        }
        .task {
            // Request access once; refresh() is called automatically on grant
            await CalendarManager.shared.requestAccessIfNeeded()
        }
    }

    // MARK: - Header (mirrors TaskGroupSection style)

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

                Text("CALENDAR")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .kerning(0.5)

                Text("\(todayEvents.count)")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.14), in: Capsule())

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

// MARK: - Event Row (panel)

struct CalendarEventRow: View {
    let event: EKEvent
    @State private var isChecked = false

    private var calColor: Color { Color(cgColor: event.calendar.cgColor) }
    private var links: MeetingJoinLinks { MeetingJoinLinkExtractor.extract(from: event) }

    /// True when the meeting starts within the next 30 minutes and hasn't ended.
    private var isImminent: Bool {
        let now = Date.now
        return event.startDate > now &&
               event.startDate <= now.addingTimeInterval(30 * 60)
    }

    var body: some View {
        HStack(spacing: 8) {
            // Checkbox — same tap target size as TaskRowView
            Button {
                withAnimation(.easeInOut(duration: 0.18)) { isChecked = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                    CalendarManager.shared.dismiss(event.eventIdentifier ?? "")
                }
            } label: {
                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isChecked ? calColor : Color(nsColor: .tertiaryLabelColor))
                    .font(.system(size: 15))
            }
            .buttonStyle(.plain)

            // Calendar colour strip
            RoundedRectangle(cornerRadius: 2)
                .fill(calColor)
                .frame(width: 3, height: 30)

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title ?? "Untitled Event")
                    .font(.callout)
                    .lineLimit(1)
                    .strikethrough(isChecked, color: .secondary)
                    .foregroundStyle(isChecked ? .secondary : .primary)

                HStack(spacing: 4) {
                    Text(event.startDate, style: .time)
                    Text("–")
                    Text(event.endDate, style: .time)
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

            Spacer()

            // Join button — shown when a conferencing link exists and meeting is within 30 min
            if isImminent, let joinURL = links.joinURL {
                Button {
                    NSWorkspace.shared.open(joinURL)
                } label: {
                    Label("Join", systemImage: "video.fill")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.blue, in: Capsule())
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .opacity(isChecked ? 0.5 : 1.0)
        .animation(.easeInOut(duration: 0.18), value: isChecked)
    }
}
