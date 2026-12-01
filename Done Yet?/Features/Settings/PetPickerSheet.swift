import SwiftUI

/// Pick the widget's pet. The preview shows it on a widget in the current accent.
struct PetPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(PurchaseService.self) private var purchaseService
    @Bindable var petManager: WidgetPetManager
    @State private var previewCompleted = true
    @State private var pendingPet: WidgetPet
    @State private var showingPaywall = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)
    private let accent = AccentOption.current

    init(petManager: WidgetPetManager) {
        self.petManager = petManager
        _pendingPet = State(initialValue: petManager.pet)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    previewSection
                    petGroup("Included", WidgetPet.included)
                    petGroup("Pro", WidgetPet.premium)
                }
                .padding()
            }
            .background(AppColors.pageBackground)
            .navigationTitle("Pet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CancelToolbarButton { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    ConfirmToolbarButton(action: apply)
                        .disabled(pendingPet == petManager.pet)
                }
            }
            .sheet(isPresented: $showingPaywall) {
                ProPaywallView(
                    purchaseService: purchaseService,
                    headline: "Done Yet? Pro",
                    message: "Extra pets are included with Pro."
                )
            }
        }
        .presentationDetents([.large])
        .presentationBackground(AppColors.pageBackground)
        .presentationDragIndicator(.visible)
    }

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Preview")
                .font(HandFont.meta)
                .foregroundStyle(AppColors.textSecondary)

            WidgetFace(
                title: "Locked my Door?",
                buttonText: "DONE YET?",
                isCompleted: previewCompleted,
                accent: accent,
                pet: pendingPet,
                style: .small,
                showsInteractiveButton: true,
                onComplete: { previewCompleted = true }
            )
            .frame(width: WidgetLayout.smallPreviewSize, height: WidgetLayout.smallPreviewSize)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .frame(maxWidth: .infinity)

            if !previewCompleted {
                Button("Show Pet") { previewCompleted = true }
                    .font(HandFont.meta)
                    .frame(maxWidth: .infinity)
            }
        }
        .onChange(of: pendingPet) { _, _ in previewCompleted = true }
    }

    private func petGroup(_ title: String, _ pets: [WidgetPet]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(HandFont.meta)
                .foregroundStyle(AppColors.textSecondary)

            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(pets) { petSwatch($0) }
            }
        }
    }

    private func petSwatch(_ pet: WidgetPet) -> some View {
        let isSelected = pendingPet == pet
        return Button {
            pendingPet = pet
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(Color(hex: accent.widgetBackgroundHex))
                        .frame(width: 44, height: 44)
                    WidgetPetSprite(pet: pet, color: Color(hex: accent.widgetTextHex), height: 28)
                }
                .frame(width: 44, height: 44)
                .overlay {
                    Circle()
                        .strokeBorder(AppColors.accent, lineWidth: 2)
                        .padding(-5)
                        .opacity(isSelected ? 1 : 0)
                }
                .overlay(alignment: .bottomTrailing) {
                    if pet.isPremium, !purchaseService.hasPurchasedPro {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(AppColors.textPrimary)
                            .padding(4)
                            .background(.regularMaterial, in: Circle())
                            .offset(x: 2, y: 2)
                    }
                }

                Text(pet.title)
                    .font(HandFont.caption)
                    .foregroundStyle(isSelected ? AppColors.textPrimary : AppColors.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(pet.isPremium ? "\(pet.title), Pro" : pet.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func apply() {
        guard purchaseService.canUsePremiumPet(pendingPet) else {
            showingPaywall = true
            return
        }
        petManager.pet = pendingPet
        dismiss()
    }
}
