import Auth
import Foundation

/// The two things the app asks of Supabase: sign-in, and deleting the signed-in account. Only the
/// Auth module is linked; the full SDK (database, realtime, storage, functions) tripled its weight.
///
/// The publishable key is meant to be embedded in client apps — it only grants what the project's
/// row-level security policies allow — unlike the service_role key, which must never ship.
enum SupabaseService {
    private static let projectURL = URL(string: "https://nvvrxkngvbsfshhtspuh.supabase.co")!
    private static let key = "sb_publishable_P2m6m-AyJe4PSHq_8fplIQ_n71hSEIH"

    static let auth = AuthClient(
        url: projectURL.appendingPathComponent("auth/v1"),
        headers: ["Authorization": "Bearer \(key)", "Apikey": key],
        // The full SDK's session key, so people already signed in stay signed in.
        storageKey: "sb-nvvrxkngvbsfshhtspuh-auth-token",
        localStorage: AuthClient.Configuration.defaultLocalStorage
    )

    /// Runs the `delete_user` database function as the signed-in person.
    static func deleteCurrentUser() async throws {
        let token = try await auth.session.accessToken
        var request = URLRequest(url: projectURL.appendingPathComponent("rest/v1/rpc/delete_user"))
        request.httpMethod = "POST"
        request.setValue(key, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data("{}".utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(status) else {
            let message = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.message
            throw DeletionError(message: message ?? "Couldn't delete the account. Please try again.")
        }
    }

    private struct ErrorBody: Decodable {
        let message: String
    }

    private struct DeletionError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }
}
