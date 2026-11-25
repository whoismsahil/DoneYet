import Foundation
import Supabase

/// The shared Supabase client. The anon/publishable key is meant to be embedded in client apps —
/// it only grants what the project's row-level security policies allow — unlike the service_role
/// key, which must never ship in an app.
enum SupabaseService {
    static let shared = SupabaseClient(
        supabaseURL: URL(string: "https://nvvrxkngvbsfshhtspuh.supabase.co")!,
        supabaseKey: "sb_publishable_P2m6m-AyJe4PSHq_8fplIQ_n71hSEIH"
    )
}
