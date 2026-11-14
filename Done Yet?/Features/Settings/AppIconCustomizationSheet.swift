import SwiftUI

struct AppIconCustomizationSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(PurchaseService.self) private var purchaseService

    @State private var pendingSelection: AppIconOption
    @State private var showingPaywall = false
    @State private var errorMessage: String?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    init() {
        _pendingSelection = State(initialValue: AppIconManager.resolvedCurrent())
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    Text("Orange and Green are free. The rest are included with Pro.")
                        .font(.system(size: 15))
                        .foregroundStyle(AppColors.textSecondary)

                    iconSection(title: "Free", icons: AppIconOption.included)
                    iconSection(title: "Pro", icons: AppIconOption.premium)
                }
                .padding()
            }
            .background(AppColors.pageBackground)
            .scrollContentBackground(.hidden)
            .navigationTitle("App icon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppColors.pageBackground, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        applySelection()
                    }
                    .disabled(pendingSelection == AppIconManager.resolvedCurrent())
                }
            }
            .sheet(isPresented: $showingPaywall) {
                ProPaywallView(
                    purchaseService: purchaseService,
                    headline: "Done Yet? Pro",
                    message: "Extra app icons are included with Pro."
                )
            }
            .alert("Couldn’t change icon", isPresented: errorBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                if let errorMessage {
                    Text(errorMessage)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func iconSection(title: String, icons: [AppIconOption]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppColors.textSecondary)

            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(icons) { icon in
                    iconCell(icon)
                }
            }
        }
    }

    private func iconCell(_ icon: AppIconOption) -> some View {
        Button {
            pendingSelection = icon
        } label: {
            VStack(spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    Image(icon.previewImageName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 72, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(
                                    pendingSelection == icon ? AppColors.accent : AppColors.divider,
                                    lineWidth: pendingSelection == icon ? 2 : 1
                                )
                        }

                    if pendingSelection == icon {
                        Image(systemName: "checkmark.circle.fill")
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, AppColors.accent)
                            .font(.title3)
                            .offset(x: 6, y: -6)
                    } else if icon.isPremium, !purchaseService.canUseAppIcon(icon) {
                        lockBadge
                    }
                }

                Text(icon.title)
                    .font(.caption)
                    .foregroundStyle(pendingSelection == icon ? AppColors.textPrimary : AppColors.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon.isPremium ? "\(icon.title), Premium" : icon.title)
        .accessibilityAddTraits(pendingSelection == icon ? .isSelected : [])
    }

    private var lockBadge: some View {
        Image(systemName: "lock.fill")
            .font(.system(size: 8, weight: .bold))
            .foregroundStyle(.primary)
            .padding(4)
            .background(.regularMaterial, in: Circle())
            .offset(x: 4, y: -4)
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func applySelection() {
        if pendingSelection.isPremium, !purchaseService.canUseAppIcon(pendingSelection) {
            showingPaywall = true
            return
        }

        Task {
            do {
                try await AppIconManager.apply(pendingSelection)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
