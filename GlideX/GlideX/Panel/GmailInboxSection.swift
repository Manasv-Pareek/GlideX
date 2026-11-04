import SwiftUI
import SwiftData

/// Panel section that lists starred Gmail threads as one-tap task imports.
///
/// Only visible when the user is signed in to Google. Threads that have already
/// been imported (matching `gmailThreadId` on an existing task) are hidden so
/// the section stays clean.
///
/// Tapping a row opens the thread in the default browser.
/// The "+" button imports it as a `GlideTask` and removes it from the list.
struct GmailInboxSection: View {

    @Environment(\.modelContext) private var context
    @Query private var allTasks: [GlideTask]

    private var auth = GmailAuthManager.shared

    @State private var items:     [GmailImportResult] = []
    @State private var isLoading: Bool                = false
    @State private var loadError: String?             = nil

    // MARK: - Body

    var body: some View {
        Group {
            if auth.isSignedIn && !displayItems.isEmpty {
                VStack(spacing: 0) {
                    header
                    ForEach(displayItems) { item in
                        emailRow(item)
                        if item.id != displayItems.last?.id {
                            Divider().padding(.leading, 42)
                        }
                    }
                    Divider()
                }
            }
        }
        // Initial load + reload when auth state changes
        .task(id: auth.isSignedIn) {
            guard auth.isSignedIn else { return }
            await load()
        }
        // Reload every time the panel opens (orderFront doesn't recreate the view)
        .onReceive(NotificationCenter.default.publisher(for: .glidePanelDidShow)) { _ in
            guard auth.isSignedIn else { return }
            Task { await load() }
        }
    }

    // MARK: - Data

    /// Thread IDs already imported into Glide — excluded from display.
    private var importedIDs: Set<String> {
        Set(allTasks.compactMap(\.gmailThreadId))
    }

    private var displayItems: [GmailImportResult] {
        items.filter { !importedIDs.contains($0.threadId) }
    }

    // MARK: - Load

    private func load() async {
        guard auth.isSignedIn else { return }
        isLoading = true
        loadError = nil
        defer { isLoading = false }
        do {
            items = try await GmailTaskImporter.fetchStarred(limit: 8)
        } catch {
            loadError = error.localizedDescription
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: "envelope.badge.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.red)
            Text("Gmail")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if isLoading {
                ProgressView().scaleEffect(0.55)
            } else {
                Button {
                    Task { await load() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("Refresh starred emails")
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 5)
    }

    // MARK: - Row

    private func emailRow(_ item: GmailImportResult) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "star.fill")
                .font(.caption)
                .foregroundStyle(.yellow)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.taskInput.title)
                    .font(.callout)
                    .lineLimit(1)
                if !item.sender.isEmpty {
                    Text(item.sender)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            Button {
                importAsTask(item)
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.callout)
                    .foregroundStyle(Color.accentColor)
            }
            .buttonStyle(.plain)
            .help("Import as task")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .onTapGesture {
            if let url = GmailAPIClient.threadURL(item.threadId) {
                NSWorkspace.shared.open(url)
            }
        }
    }

    // MARK: - Import

    private func importAsTask(_ item: GmailImportResult) {
        let task = GlideTask(
            title:    item.taskInput.title,
            dueDate:  item.taskInput.dueDate,
            priority: item.taskInput.priority
        )
        task.gmailThreadId = item.threadId
        task.sourceType    = .gmail

        context.insert(task)
        try? context.save()

        NotificationManager.shared.scheduleReminder(for: task)
        SpotlightIndexer.shared.reindex(task)

        // Remove star on the first message so Gmail reflects the capture
        Task {
            if let msg = (try? await GmailAPIClient.getThread(item.threadId))?.firstMessage {
                try? await GmailAPIClient.modifyMessage(msg.id, removeLabels: ["STARRED"])
            }
        }

        // Remove from local list immediately (don't wait for server round-trip)
        items.removeAll { $0.threadId == item.threadId }
    }
}
