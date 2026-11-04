import Foundation
import AuthenticationServices
import CryptoKit
import Observation

// MARK: - Presentation context helper

/// Separate NSObject subclass so GmailAuthManager doesn't need to extend NSObject,
/// which conflicts with the @Observable macro.
private final class AuthWindowProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    private lazy var window: NSWindow = {
        let w = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
            styleMask:   [],
            backing:     .buffered,
            defer:       true
        )
        w.isReleasedWhenClosed = false
        return w
    }()

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        window
    }
}

// MARK: - Auth Manager

/// Manages the Google OAuth 2.0 flow for Gmail access.
///
/// **Flow:**
/// 1. `signIn()` — opens an `ASWebAuthenticationSession` with PKCE.
/// 2. Google redirects to the reverse-DNS URL scheme registered in Info.plist.
/// 3. The authorization code is exchanged for access + refresh tokens (Keychain).
/// 4. `validAccessToken()` transparently refreshes the token when expired.
@Observable
@MainActor
final class GmailAuthManager {

    static let shared = GmailAuthManager()

    // MARK: - Observable state

    var isSignedIn: Bool   = false
    var userEmail:  String = ""
    var isLoading:  Bool   = false
    var lastError:  String = ""

    // MARK: - Token cache

    private var accessToken:  String?
    private var refreshToken: String?
    private var tokenExpiry:  Date?

    // MARK: - Helpers

    private var authSession:    ASWebAuthenticationSession?
    private let windowProvider = AuthWindowProvider()

    // MARK: - Keychain keys

    private enum Keys {
        static let access  = "gmail.accessToken"
        static let refresh = "gmail.refreshToken"
        static let expiry  = "gmail.tokenExpiry"
        static let email   = "gmail.userEmail"
    }

    // MARK: - Init

    init() { loadFromKeychain() }

    // MARK: - Sign In

    func signIn() async {
        isLoading = true
        lastError = ""
        defer { isLoading = false }

        do {
            let (verifier, challenge) = makePKCE()
            let authURL               = try buildAuthURL(challenge: challenge)
            let callbackURL           = try await openSession(url: authURL)
            let code                  = try extractCode(from: callbackURL)
            let tokens                = try await exchangeCode(code, verifier: verifier)

            store(tokens: tokens)
            let email = try await fetchUserEmail()
            userEmail = email
            KeychainHelper.save(key: Keys.email, value: email)
            isSignedIn = true

        } catch ASWebAuthenticationSessionError.canceledLogin {
            // User dismissed — not an error worth showing
        } catch {
            lastError = error.localizedDescription
        }
    }

    // MARK: - Sign Out

    func signOut() {
        [Keys.access, Keys.refresh, Keys.expiry, Keys.email].forEach {
            KeychainHelper.delete(key: $0)
        }
        accessToken  = nil
        refreshToken = nil
        tokenExpiry  = nil
        userEmail    = ""
        isSignedIn   = false
    }

    // MARK: - Token Access

    /// Returns a valid access token, refreshing if within 60 s of expiry.
    func validAccessToken() async throws -> String {
        if let token  = accessToken,
           let expiry = tokenExpiry,
           expiry > Date.now.addingTimeInterval(60) {
            return token
        }
        return try await refreshAccessToken()
    }

    // MARK: - PKCE

    private func makePKCE() -> (verifier: String, challenge: String) {
        var buf = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, buf.count, &buf)
        let verifier  = Data(buf).base64URLEncoded()
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncoded()
        return (verifier, challenge)
    }

    // MARK: - Auth URL

    private func buildAuthURL(challenge: String) throws -> URL {
        var c = URLComponents(string: GmailSecrets.authEndpoint)!
        c.queryItems = [
            .init(name: "client_id",             value: GmailSecrets.clientID),
            .init(name: "redirect_uri",          value: GmailSecrets.redirectURI),
            .init(name: "response_type",         value: "code"),
            .init(name: "scope",                 value: GmailSecrets.scopes),
            .init(name: "code_challenge",        value: challenge),
            .init(name: "code_challenge_method", value: "S256"),
            .init(name: "access_type",           value: "offline"),
            .init(name: "prompt",                value: "consent"),
        ]
        guard let url = c.url else { throw GmailAuthError.badURL }
        return url
    }

    // MARK: - Session

    private func openSession(url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { cont in
            let session = ASWebAuthenticationSession(
                url:               url,
                callbackURLScheme: GmailSecrets.redirectScheme
            ) { callbackURL, error in
                if let error      { cont.resume(throwing: error); return }
                guard let callbackURL else {
                    cont.resume(throwing: GmailAuthError.noCallbackURL); return
                }
                cont.resume(returning: callbackURL)
            }
            session.presentationContextProvider       = windowProvider
            session.prefersEphemeralWebBrowserSession = false
            authSession = session
            session.start()
        }
    }

    private func extractCode(from url: URL) throws -> String {
        guard let code = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "code" })?.value
        else { throw GmailAuthError.noAuthCode }
        return code
    }

    // MARK: - Token Exchange

    private func exchangeCode(_ code: String, verifier: String) async throws -> TokenResponse {
        var req = URLRequest(url: URL(string: GmailSecrets.tokenEndpoint)!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = formEncode([
            "code":          code,
            "client_id":     GmailSecrets.clientID,
            "client_secret": GmailSecrets.clientSecret,
            "redirect_uri":  GmailSecrets.redirectURI,
            "grant_type":    "authorization_code",
            "code_verifier": verifier,
        ])
        let (data, _) = try await URLSession.shared.data(for: req)
        let response   = try JSONDecoder().decode(TokenResponse.self, from: data)
        if let errMsg = response.error {
            let detail = response.error_description ?? errMsg
            throw GmailAuthError.tokenError(detail)
        }
        return response
    }

    private func refreshAccessToken() async throws -> String {
        guard let refresh = refreshToken else { throw GmailAuthError.notSignedIn }

        var req = URLRequest(url: URL(string: GmailSecrets.tokenEndpoint)!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = formEncode([
            "refresh_token": refresh,
            "client_id":     GmailSecrets.clientID,
            "client_secret": GmailSecrets.clientSecret,
            "grant_type":    "refresh_token",
        ])
        let (data, _) = try await URLSession.shared.data(for: req)
        let response   = try JSONDecoder().decode(TokenResponse.self, from: data)
        if let errMsg = response.error {
            throw GmailAuthError.tokenError(response.error_description ?? errMsg)
        }
        guard let newToken = response.access_token else {
            throw GmailAuthError.tokenError("No access token in refresh response")
        }
        store(tokens: TokenResponse(
            access_token:      newToken,
            refresh_token:     response.refresh_token ?? refresh,
            expires_in:        response.expires_in,
            token_type:        response.token_type,
            error:             nil,
            error_description: nil
        ))
        return newToken
    }

    // MARK: - User Info

    private func fetchUserEmail() async throws -> String {
        let token = try await validAccessToken()
        var req = URLRequest(url: URL(string: "https://www.googleapis.com/oauth2/v2/userinfo")!)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _) = try await URLSession.shared.data(for: req)
        let info = try JSONDecoder().decode(UserInfoResponse.self, from: data)
        return info.email ?? "Google Account"
    }

    // MARK: - Persistence

    private func store(tokens: TokenResponse) {
        if let token = tokens.access_token {
            accessToken = token
            KeychainHelper.save(key: Keys.access, value: token)
        }
        refreshToken = tokens.refresh_token ?? refreshToken
        tokenExpiry  = Date.now.addingTimeInterval(Double(tokens.expires_in ?? 3600))
        if let rt = tokens.refresh_token { KeychainHelper.save(key: Keys.refresh, value: rt) }
        KeychainHelper.save(key: Keys.expiry, value: ISO8601DateFormatter().string(from: tokenExpiry!))
    }

    private func loadFromKeychain() {
        accessToken  = KeychainHelper.load(key: Keys.access)
        refreshToken = KeychainHelper.load(key: Keys.refresh)
        userEmail    = KeychainHelper.load(key: Keys.email) ?? ""
        if let s = KeychainHelper.load(key: Keys.expiry) {
            tokenExpiry = ISO8601DateFormatter().date(from: s)
        }
        isSignedIn = refreshToken != nil
    }

    // MARK: - Helpers

    private func formEncode(_ params: [String: String]) -> Data? {
        params
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")" }
            .joined(separator: "&")
            .data(using: .utf8)
    }
}

// MARK: - Models

private struct TokenResponse: Decodable {
    let access_token:      String?
    let refresh_token:     String?
    let expires_in:        Int?
    let token_type:        String?
    // Present when Google returns an error instead of a token
    let error:             String?
    let error_description: String?
}

private struct UserInfoResponse: Decodable {
    let email: String?
}

// MARK: - Errors

enum GmailAuthError: LocalizedError {
    case badURL, noCallbackURL, noAuthCode, notSignedIn
    case tokenError(String)

    var errorDescription: String? {
        switch self {
        case .badURL:              return "Could not build OAuth URL."
        case .noCallbackURL:       return "No callback URL from OAuth session."
        case .noAuthCode:          return "No authorization code in callback."
        case .notSignedIn:         return "Not signed in to Google."
        case .tokenError(let msg): return "Token error: \(msg)"
        }
    }
}

// MARK: - Data + Base64URL

private extension Data {
    func base64URLEncoded() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
