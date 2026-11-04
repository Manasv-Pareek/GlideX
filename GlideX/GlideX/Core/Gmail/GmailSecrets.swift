import Foundation

/// OAuth 2.0 credentials for the Gmail integration.
///
/// **Setup:**
/// 1. Create a file `GlideX/GlideX/Core/Gmail/GmailClientSecret.swift` (add it to .gitignore)
///    containing:
///      ```swift
///      // GmailClientSecret.swift — NEVER commit this file
///      extension GmailSecrets {
///          static let clientSecret = "GOCSPX-your-secret-here"
///      }
///      ```
/// 2. The client ID is not sensitive — it is embedded here and in the URL scheme.
enum GmailSecrets {
    // MARK: - Client credentials

    /// OAuth client ID from Google Cloud Console (Desktop app type).
    static let clientID = "620675961035-1cidk6cu6eefkdf2b1ffea5dblug4mid.apps.googleusercontent.com"

    /// Defined in GmailClientSecret.swift (gitignored). Do NOT add here.
    // static let clientSecret: String  ← provided in GmailClientSecret.swift

    // MARK: - OAuth endpoints

    static let authEndpoint  = "https://accounts.google.com/o/oauth2/v2/auth"
    static let tokenEndpoint = "https://oauth2.googleapis.com/token"

    // MARK: - Redirect

    /// Reverse-DNS scheme Google derives from the client ID.
    /// Registered in Info.plist CFBundleURLTypes — no Cloud Console config needed.
    static let redirectScheme = "com.googleusercontent.apps.620675961035-1cidk6cu6eefkdf2b1ffea5dblug4mid"
    static let redirectURI    = "\(redirectScheme):/oauth2callback"

    // MARK: - Scopes

    /// Read threads + modify labels + basic profile (email address for the Accounts UI).
    static let scopes = "openid email https://www.googleapis.com/auth/gmail.readonly https://www.googleapis.com/auth/gmail.modify"
}
