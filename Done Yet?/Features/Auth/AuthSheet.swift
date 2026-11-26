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
                Text("Syncing across devices")
                    .font(HandFont.meta)
                    .foregroundStyle(AppColors.textSecondary)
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

/// The sign-in/sign-up form. Modelled on the minimal, mostly-wordless sign-in screens in apps
/// like One Year and Grug: a bit of bare branding up top, the form fields, one primary button,
/// and Apple as a smaller secondary option below it rather than a second headline act — no
/// explanatory paragraphs.
private struct SignInForm: View {
    @Environment(AuthService.self) private var authService

    @State private var isSigningUp = false
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Spacer(minLength: 24)

                Image(AppIconManager.resolvedCurrent().previewImageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                Text(isSigningUp ? "Create Account" : "Welcome Back")
                    .font(HandFont.title)
                    .foregroundStyle(AppColors.textPrimary)
                    .contentTransition(.opacity)

                if authService.needsEmailConfirmation {
                    Text("Check your email to confirm, then sign in.")
                        .font(HandFont.meta)
                        .foregroundStyle(AppColors.accentText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, AppLayout.sideMargin)
                }

                VStack(spacing: 12) {
                    if isSigningUp {
                        field("Name", text: $name, contentType: .name)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    field("Email", text: $email, contentType: .emailAddress, keyboard: .emailAddress)
                    field("Password", text: $password, contentType: .password, isSecure: true)
                }
                .padding(.horizontal, AppLayout.sideMargin)
                .padding(.top, 8)

                Button {
                    Task {
                        if isSigningUp {
                            await authService.signUp(name: name, email: email, password: password)
                        } else {
                            await authService.signIn(email: email, password: password)
                        }
                    }
                } label: {
                    Text(isSigningUp ? "Sign Up" : "Sign In")
                        .font(HandFont.body)
                        .contentTransition(.opacity)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.plain)
                .foregroundStyle(AppColors.onAccent)
                .background(AppColors.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, AppLayout.sideMargin)
                .disabled(email.isEmpty || password.isEmpty || authService.isLoading)
                .opacity(email.isEmpty || password.isEmpty ? 0.5 : 1)

                Button {
                    withAnimation(.easeInOut(duration: 0.28)) { isSigningUp.toggle() }
                } label: {
                    Text(isSigningUp ? "Sign In instead" : "Sign Up instead")
                        .font(HandFont.meta)
                        .foregroundStyle(AppColors.accentText)
                        .contentTransition(.opacity)
                }
                .buttonStyle(.plain)

                SignInWithAppleButton(.signIn) { request in
                    request.requestedScopes = [.fullName, .email]
                } onCompletion: { result in
                    Task { await authService.handleAppleSignIn(result) }
                }
                .signInWithAppleButtonStyle(.black)
                .frame(height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, AppLayout.sideMargin)
                .padding(.top, 8)

                Spacer(minLength: 24)
            }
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
