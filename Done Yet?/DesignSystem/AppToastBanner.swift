import Observation
import SwiftUI

@Observable
@MainActor
final class AppToastBanner {
    private(set) var message: String?
    private var hideTask: Task<Void, Never>?

    func show(_ message: String) {
        hideTask?.cancel()
        withAnimation(.spring(duration: 0.38, bounce: 0.24)) {
            self.message = message
        }
        hideTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3.2))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.28)) {
                self.message = nil
            }
        }
    }
}

struct ProminentToastBar: View {
    let message: String

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2.weight(.semibold))
                .symbolRenderingMode(.hierarchical)

            Text(message)
                .font(HandFont.body)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .foregroundStyle(AppColors.pageBackground)
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.textPrimary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        // A literal black shadow barely reads against an already-dark page in dark mode; the
        // bar's own colour (near-white there) keeps a visible lift in both modes.
        .shadow(color: AppColors.textPrimary.opacity(0.28), radius: 18, y: 10)
        .padding(.horizontal, 16)
        .accessibilityAddTraits(.isStaticText)
    }
}
