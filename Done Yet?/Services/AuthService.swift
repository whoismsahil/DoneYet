import AuthenticationServices
import Foundation
import Supabase

/// Sign-in is entirely optional — the app works fully offline without it (see `ReminderService`).
/// Signing in only turns on sync across devices.
@Observable
@MainActor
final class AuthService {
    private(set) var user: User?
    private(set) var errorMessage: String?
    private(set) var isLoading = false
    /// Set after a sign-up that didn't come back with a session — Supabase's default project
    /// settings require confirming the email address before it signs the person in.
    private(set) var needsEmailConfirmation = false

    private var client: AuthClient { SupabaseService.shared.auth }
    /// Apple only hands back the person's name on the very first authorization; there's nowhere
    /// else to read it again later, so it's captured then and kept here, keyed by user id.
    private static let nameDefaults = UserDefaults.standard
    private static func nameKey(for id: UUID) -> String { "auth_display_name_\(id.uuidString)" }

    var isSignedIn: Bool { user != nil }

    /// What Settings shows: a saved display name, else the email, else a generic fallback.
    var displayName: String? {
        guard let user else { return nil }
        if let name = Self.nameDefaults.string(forKey: Self.nameKey(for: user.id)), !name.isEmpty {
            return name
        }
        if case let .string(name)? = user.userMetadata["name"], !name.isEmpty {
            return name
        }
        return user.email
    }

    init() {
        user = client.currentUser
        Task { await observeAuthChanges() }
    }

    private func observeAuthChanges() async {
        for await (_, session) in client.authStateChanges {
            user = session?.user
        }
    }

    // MARK: - Email and password

    func signUp(name: String, email: String, password: String) async {
        await perform {
            let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let response = try await self.client.signUp(
                email: email,
                password: password,
                data: trimmedName.isEmpty ? nil : ["name": .string(trimmedName)]
            )
            if !trimmedName.isEmpty {
                Self.nameDefaults.set(trimmedName, forKey: Self.nameKey(for: response.user.id))
            }
            self.needsEmailConfirmation = response.session == nil
            // Only a confirmed session means the person is actually signed in — setting `user`
            // from `response.user` regardless of `session` showed a signed-in account view for
            // one that still needed email confirmation and had no real session yet.
            if let session = response.session {
                self.user = session.user
            }
        }
    }

    func signIn(email: String, password: String) async {
        await perform {
            let session = try await self.client.signIn(email: email, password: password)
            self.needsEmailConfirmation = false
            self.user = session.user
        }
    }

    // MARK: - Sign in with Apple

    /// Called with the raw authorization from `SignInWithAppleButton`'s completion.
    func handleAppleSignIn(_ result: Result<ASAuthorization, Error>) async {
        switch result {
        case .failure(let error):
            // The person cancelling the sheet isn't an error worth surfacing.
            if (error as? ASAuthorizationError)?.code != .canceled {
                errorMessage = error.localizedDescription
            }
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = credential.identityToken,
                  let idToken = String(data: tokenData, encoding: .utf8) else {
                errorMessage = "Apple didn't return a usable credential."
                return
            }
            let name = credential.fullName.flatMap { components -> String? in
                let formatted = PersonNameComponentsFormatter().string(from: components)
                return formatted.isEmpty ? nil : formatted
            }
            await perform {
                let session = try await self.client.signInWithIdToken(
                    credentials: OpenIDConnectCredentials(provider: .apple, idToken: idToken)
                )
                if let name {
                    Self.nameDefaults.set(name, forKey: Self.nameKey(for: session.user.id))
                }
                self.needsEmailConfirmation = false
                self.user = session.user
            }
        }
    }

    // MARK: - Sign out

    func signOut() async {
        await perform {
            try await self.client.signOut()
            self.user = nil
            self.needsEmailConfirmation = false
        }
    }

    // MARK: - Delete account

    /// Permanently deletes the signed-in person's account and all their auth data. Calls the
    /// `delete_user` Postgres function (see `supabase/delete_user.sql`) rather than the admin API,
    /// so this never needs the service-role key on device: the function runs as its owner but is
    /// written to only ever delete `auth.uid()` — the caller's own row, nothing else.
    func deleteAccount() async {
        await perform {
            _ = try await SupabaseService.shared.rpc("delete_user").execute()
            if let currentUser = self.user {
                Self.nameDefaults.removeObject(forKey: Self.nameKey(for: currentUser.id))
            }
            // The account is already gone server-side at this point, so the sign-out call is
            // just local cleanup — whether or not it round-trips successfully doesn't matter.
            try? await self.client.signOut()
            self.user = nil
            self.needsEmailConfirmation = false
        }
    }

    func clearError() {
        errorMessage = nil
    }

    private func perform(_ action: () async throws -> Void) async {
        isLoading = true
        defer { isLoading = false }
        do {
            try await action()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
