import AuthenticationServices
import SwiftUI

/// Sign-in is entirely optional — the app works fully offline without it. Signing in only turns
/// on syncing reminders across devices. Shows the sign-in/sign-up form when signed out, or the
/// account's name with a sign-out option once signed in.
struct AuthSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AuthService.self) private var authService
    @State private var showingDeleteConfirmation = false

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
            .alert(
                "Delete your account?",
                isPresented: $showingDeleteConfirmation
            ) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    Task { await authService.deleteAccount() }
                }
            } message: {
                Text("This permanently deletes your account. It can't be undone. Your reminders stay on this device either way — this only removes the signed-in account and sync.")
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
            VStack(spacing: 12) {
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

                Button {
                    showingDeleteConfirmation = true
                } label: {
                    Text("Delete Account")
                        .font(HandFont.meta)
                        .foregroundStyle(AppColors.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, AppLayout.sideMargin)
            .padding(.bottom, 24)
        }
    }

    private var signedOutView: some View {
        SignInForm()
    }
}

/// The sign-in/sign-up form, following Todoist's own flow and layout: email comes first on its
/// own step with a single "Continue", password (and name, signing up) only appear on a second
/// step once the email's in — rather than one long form — with the entered email shown as a
/// back-able breadcrumb, and Apple offered as one outlined button below a divider rather than
/// styled as an equal, competing headline action.
private struct SignInForm: View {
    @Environment(AuthService.self) private var authService

    @State private var isSigningUp = false
    @State private var showingCredentials = false
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @FocusState private var focusedField: Field?

    private enum Field {
        case name, email, password
    }

    private var isEmailValid: Bool {
        email.contains("@") && email.contains(".")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                if authService.needsEmailConfirmation {
                    Text("Check your email to confirm, then log in.")
                        .font(HandFont.meta)
                        .foregroundStyle(AppColors.accentText)
                }

                if showingCredentials {
                    credentialsStep
                        .transition(.opacity.combined(with: .move(edge: .trailing)))
                } else {
                    emailStep
                        .transition(.opacity.combined(with: .move(edge: .leading)))
                }
            }
            .padding(.horizontal, AppLayout.sideMargin)
            .padding(.top, 24)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Spacer(minLength: 0)
                Image(AppIconManager.resolvedCurrent().previewImageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                Spacer(minLength: 0)
            }

            if showingCredentials {
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) { showingCredentials = false }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text(email)
                    }
                    .font(HandFont.meta)
                    .foregroundStyle(AppColors.textSecondary)
                }
                .buttonStyle(.plain)
            }

            Text(isSigningUp ? "Create your account" : "Log in")
                .font(HandFont.title)
                .foregroundStyle(AppColors.textPrimary)
                .contentTransition(.opacity)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Step 1: email

    private var emailStep: some View {
        VStack(spacing: 16) {
            field("Email", text: $email, contentType: .emailAddress, keyboard: .emailAddress)
                .focused($focusedField, equals: .email)
                .onSubmit(continueFromEmail)
                .submitLabel(.continue)

            primaryButton("Continue", action: continueFromEmail)
                .disabled(!isEmailValid)
                .opacity(isEmailValid ? 1 : 0.5)

            divider

            appleButton

            toggleLink
        }
    }

    private func continueFromEmail() {
        guard isEmailValid else { return }
        withAnimation(.easeInOut(duration: 0.25)) {
            showingCredentials = true
        }
        focusedField = isSigningUp ? .name : .password
    }

    // MARK: - Step 2: password (and name, signing up)

    private var credentialsStep: some View {
        VStack(spacing: 16) {
            if isSigningUp {
                field("Name", text: $name, contentType: .name)
                    .focused($focusedField, equals: .name)
            }
            field("Password", text: $password, contentType: .password, isSecure: true)
                .focused($focusedField, equals: .password)

            primaryButton(isSigningUp ? "Sign Up" : "Log In") {
                Task {
                    if isSigningUp {
                        await authService.signUp(name: name, email: email, password: password)
                    } else {
                        await authService.signIn(email: email, password: password)
                    }
                }
            }
            .disabled(password.isEmpty || authService.isLoading)
            .opacity(password.isEmpty ? 0.5 : 1)
        }
    }

    // MARK: - Shared pieces

    private var divider: some View {
        HStack(spacing: 12) {
            Rectangle().fill(AppColors.divider).frame(height: 1)
            Text("or").font(HandFont.meta).foregroundStyle(AppColors.textSecondary)
            Rectangle().fill(AppColors.divider).frame(height: 1)
        }
    }

    /// Todoist offers its other sign-in methods as outlined, equal-weight buttons below a
    /// divider — never styled to compete with the primary email flow above it.
    private var appleButton: some View {
        SignInWithAppleButton(.signIn) { request in
            request.requestedScopes = [.fullName, .email]
        } onCompletion: { result in
            Task { await authService.handleAppleSignIn(result) }
        }
        .signInWithAppleButtonStyle(.whiteOutline)
        .frame(height: 50)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(AppColors.divider, lineWidth: 1)
        }
    }

    private var toggleLink: some View {
        HStack(spacing: 4) {
            Text(isSigningUp ? "Already have an account?" : "New here?")
                .foregroundStyle(AppColors.textSecondary)
            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    isSigningUp.toggle()
                    showingCredentials = false
                }
            } label: {
                Text(isSigningUp ? "Log in" : "Create account")
                    .foregroundStyle(AppColors.accentText)
                    .contentTransition(.opacity)
            }
            .buttonStyle(.plain)
        }
        .font(HandFont.meta)
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, 4)
    }

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(HandFont.body)
                .contentTransition(.opacity)
                .frame(maxWidth: .infinity, minHeight: 50)
        }
        .buttonStyle(.plain)
        .foregroundStyle(AppColors.onAccent)
        .background(AppColors.accent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
        .background(AppColors.cardBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
