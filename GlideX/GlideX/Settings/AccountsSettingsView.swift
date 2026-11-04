import SwiftUI

/// Settings tab for connected external accounts (currently: Gmail).
struct AccountsSettingsView: View {

    private var auth = GmailAuthManager.shared

    var body: some View {
        Form {
            Section {
                gmailRow
            } header: {
                Text("Connected Accounts")
            } footer: {
                Text("Glide uses read and modify access to show starred emails as tasks. No emails are stored — only the subject, sender, and thread ID.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .padding(.vertical)
    }

    // MARK: - Gmail Row

    private var gmailRow: some View {
        HStack(spacing: 12) {
            // Gmail icon
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.red.opacity(0.12))
                    .frame(width: 36, height: 36)
                Image(systemName: "envelope.fill")
                    .foregroundStyle(.red)
                    .font(.system(size: 16))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Gmail")
                    .font(.body)
                if auth.isSignedIn {
                    Text(auth.userEmail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Not connected")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)

            if auth.isLoading {
                ProgressView()
                    .scaleEffect(0.75)
            } else if auth.isSignedIn {
                Button("Disconnect", role: .destructive) {
                    auth.signOut()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            } else {
                Button("Connect") {
                    Task { await auth.signIn() }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(.vertical, 4)
        .alert("Sign-in error", isPresented: .constant(!auth.lastError.isEmpty)) {
            Button("OK") { auth.lastError = "" }
        } message: {
            Text(auth.lastError)
        }
    }
}

#Preview {
    AccountsSettingsView()
}
