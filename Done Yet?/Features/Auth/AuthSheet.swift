import AuthenticationServices
import SwiftUI

/// Sign-in is entirely optional — the app works fully offline without it. Signing in only turns
/// on syncing reminders across devices. Shows the sign-in/sign-up form when signed out, or the
/// account's name with a sign-out option once signed in.
struct AuthSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AuthService.self) private var authService

    var body: some View {
        NavigationStack {
            Group {
                if authService.isSignedIn {
                    signedInView
                } else {
                    signedOutView
                }
            }
            .background(AppColors.pageBackground)
            .navigationTitle(authService.isSignedIn ? "Account" : "Sign In")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    ConfirmToolbarButton { dismiss() }
                }
            }
            .alert(
                "Something went wrong",
                isPresented: Binding(
                    get: { authService.errorMessage != nil },
                    set: { if !$0 { authService.clearError() } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(authService.errorMessage ?? "")
            }
        }
        .tint(AppColors.accent)
        .presentationDragIndicator(.visible)
    }

    private var signedInView: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 0)
            VStack(spacing: 8) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(AppColors.accent)
                Text(authService.displayName ?? "Signed in")
                    .font(HandFont.title)
                    .foregroundStyle(AppColors.textPrimary)
                Text("Your reminders sync across your signed-in devices.")
                    .font(HandFont.callout)
                    .foregroundStyle(AppColors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, AppLayout.sideMargin)
            Spacer(minLength: 0)
            Button(role: .destructive) {
                Task { await authService.signOut() }
            } label: {
                Text("Sign Out")
                    .font(HandFont.body)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.red)
            .background(AppColors.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal, AppLayout.sideMargin)
            .padding(.bottom, 24)
        }
    }

    private var signedOutView: some View {
        SignInForm()
    }
}

/// The sign-in/sign-up form: Sign in with Apple, then email and password.
private struct SignInForm: View {
    @Environment(AuthService.self) private var authService

    @State private var isSigningUp = false
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("Sign in to sync your reminders across devices. The app keeps working fully offline either way.")
                    .font(HandFont.callout)
                    .foregroundStyle(AppColors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, AppLayout.sideMargin)

                if authService.needsEmailConfirmation {
                    Text("Check your email to confirm your account, then sign in.")
                        .font(HandFont.callout)
                        .foregroundStyle(AppColors.accentText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, AppLayout.sideMargin)
                }

                SignInWithAppleButton(.signIn) { request in
                    request.requestedScopes = [.fullName, .email]
                } onCompletion: { result in
                    Task { await authService.handleAppleSignIn(result) }
                }
                .signInWithAppleButtonStyle(.black)
                .frame(height: 50)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, AppLayout.sideMargin)

                HStack(spacing: 12) {
                    Rectangle().fill(AppColors.divider).frame(height: 1)
                    Text("or").font(HandFont.meta).foregroundStyle(AppColors.textSecondary)
                    Rectangle().fill(AppColors.divider).frame(height: 1)
                }
                .padding(.horizontal, AppLayout.sideMargin)

                VStack(spacing: 12) {
                    if isSigningUp {
                        field("Name", text: $name, contentType: .name)
                    }
                    field("Email", text: $email, contentType: .emailAddress, keyboard: .emailAddress)
                    field("Password", text: $password, contentType: .password, isSecure: true)
                }
                .padding(.horizontal, AppLayout.sideMargin)

                Button {
                    Task {
                        if isSigningUp {
                            await authService.signUp(name: name, email: email, password: password)
                        } else {
                            await authService.signIn(email: email, password: password)
                        }
                    }
                } label: {
                    Text(isSigningUp ? "Create Account" : "Sign In")
                        .font(HandFont.body)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.plain)
                .foregroundStyle(AppColors.onAccent)
                .background(AppColors.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, AppLayout.sideMargin)
                .disabled(email.isEmpty || password.isEmpty || authService.isLoading)
                .opacity(email.isEmpty || password.isEmpty ? 0.5 : 1)

                Button {
                    withAnimation(.snappy) { isSigningUp.toggle() }
                } label: {
                    Text(isSigningUp ? "Already have an account? Sign In" : "Don't have an account? Sign Up")
                        .font(HandFont.meta)
                        .foregroundStyle(AppColors.accentText)
                }
                .buttonStyle(.plain)
                .padding(.bottom, 24)
            }
            .padding(.top, 12)
        }
    }

    private func field(
        _ title: String,
        text: Binding<String>,
        contentType: UITextContentType,
        keyboard: UIKeyboardType = .default,
        isSecure: Bool = false
    ) -> some View {
        Group {
            if isSecure {
                SecureField(title, text: text)
            } else {
                TextField(title, text: text)
                    .keyboardType(keyboard)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
        }
        .textContentType(contentType)
        .font(HandFont.body)
        .foregroundStyle(AppColors.textPrimary)
        .padding(.horizontal, 16)
        .frame(minHeight: 50)
        .background(AppColors.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
