import SwiftUI

/// Pick the accent colour. Each one also tints the app's backgrounds, and applies straight away.
/// Pro colours carry a lock until Pro is bought; while limits are off (staging) they still apply.
struct AccentColorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(PurchaseService.self) private var purchaseService
    @AppStorage(AccentOption.storageKey, store: AccentOption.store) private var selection = AccentOption.tangerine.rawValue
    @State private var showingPaywall = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 5)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("Your widget uses this color too.")
                        .font(HandFont.callout)
                        .foregroundStyle(AppColors.textSecondary)

                    section("Free", AccentOption.allCases.filter { !$0.isPremium })
                    section("Pro", AccentOption.allCases.filter(\.isPremium))
                }
                .padding(16)
            }
            // Colours resolve when drawn; a new identity redraws the sheet in the new accent.
            .id(selection)
            .background(AppColors.pageBackground)
            .navigationTitle("Accent color")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    ConfirmToolbarButton { dismiss() }
                }
            }
            .sheet(isPresented: $showingPaywall) {
                ProPaywallView(
                    purchaseService: purchaseService,
                    headline: "Done Yet? Pro",
                    message: "More accent colors are included with Pro."
                )
            }
        }
        .tint(AppColors.accent)
    }

    private func section(_ title: String, _ options: [AccentOption]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(HandFont.callout)
                .foregroundStyle(AppColors.textSecondary)
                .accessibilityAddTraits(.isHeader)

            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(options) { option in
                    swatch(option)
                }
            }
        }
    }

    private func swatch(_ option: AccentOption) -> some View {
        let isSelected = selection == option.rawValue
        let showsLock = option.isPremium && !purchaseService.hasPurchasedPro
        return Button {
            if purchaseService.canUseAccent(option) {
                withAnimation(.snappy) { AccentOption.set(option) }
            } else {
                showingPaywall = true
            }
        } label: {
            VStack(spacing: 8) {
                Circle()
                    .fill(Self.color(option.hex))
                    .frame(width: 40, height: 40)
                    .overlay {
                        Circle()
                            .strokeBorder(AppColors.textPrimary, lineWidth: 2)
                            .padding(-4)
                            .opacity(isSelected ? 1 : 0)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if showsLock {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(AppColors.textPrimary)
                                .padding(4)
                                .background(.regularMaterial, in: Circle())
                                .offset(x: 4, y: 4)
                        }
                    }
                Text(option.title.lowercased())
                    .font(HandFont.caption)
                    .foregroundStyle(isSelected ? AppColors.textPrimary : AppColors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.title)
        .accessibilityValue(showsLock ? "Pro" : "")
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }

    private static func color(_ hex: UInt32) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
