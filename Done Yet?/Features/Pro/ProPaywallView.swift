import SwiftUI

struct ProPaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var purchaseService: PurchaseService
    var headline: String = "Done Yet? Pro"
    var message: String = "More reminders, widgets, colors, pets, and icons."

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if purchaseService.hasPurchasedPro {
                        membershipContent
                    } else {
                        purchaseContent
                    }

                    if let error = purchaseService.lastErrorMessage {
                        Text(error)
                            .font(HandFont.meta)
                            .foregroundStyle(.red)
                    }
                }
                .padding()
            }
            .background(AppColors.pageBackground)
            .navigationTitle("Pro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppColors.pageBackground, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CancelToolbarButton(label: "Close") { dismiss() }
                }
            }
            .presentationBackground(AppColors.pageBackground)
            .task {
                await purchaseService.refresh()
            }
        }
    }

    private var membershipContent: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Your plan")
                .font(HandFont.size(32, relativeTo: .title))
                .foregroundStyle(AppColors.textPrimary)

            VStack(alignment: .leading, spacing: 12) {
                labeledRow("Plan", purchaseService.activePlan?.membershipTitle ?? "Pro")
                labeledRow("Status", purchaseService.membershipStatusText)

                if let plan = purchaseService.activePlan, plan.isSubscription {
                    labeledRow(
                        "Billing",
                        purchaseService.willAutoRenew ? "Auto-renew on" : "Auto-renew off"
                    )
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColors.hover, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if purchaseService.activePlan?.isSubscription == true {
                VStack(alignment: .leading, spacing: 8) {
                    Button {
                        Task { await purchaseService.openManageSubscriptions() }
                    } label: {
                        Text("Manage Subscription")
                            .font(HandFont.body)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(AppColors.textPrimary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .foregroundStyle(AppColors.pageBackground)
                    }
                    .buttonStyle(.plain)

                    Text("Change or cancel this plan in Apple’s subscription settings.")
                        .font(HandFont.meta)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("A lifetime purchase does not renew.")
                    .font(HandFont.meta)
                    .foregroundStyle(.secondary)
            }

            Button("Restore Purchases") {
                Task { await purchaseService.restore() }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var purchaseContent: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text(headline)
                    .font(HandFont.size(32, relativeTo: .title))
                    .foregroundStyle(AppColors.textPrimary)

                Text(message)
                    .font(HandFont.callout)
                    .foregroundStyle(AppColors.textSecondary)
            }

            VStack(alignment: .leading, spacing: 12) {
                benefit("Unlimited reminders. Free includes \(ProLimits.freeReminderLimit).")
                benefit("Unlimited widgets. Free includes \(ProLimits.freeWidgetLimit).")
                benefit("More widget colors")
                benefit("More pets")
                benefit("More app icons")
            }

            VStack(spacing: 12) {
                ForEach(ProPlan.allCases) { plan in
                    planButton(plan)
                }
            }

            Button("Restore Purchases") {
                Task { await purchaseService.restore() }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func labeledRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
        }
        .font(HandFont.callout)
    }

    private func benefit(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark")
                .font(HandFont.meta)
                .foregroundStyle(AppColors.textSecondary)
            Text(text)
                .font(HandFont.callout)
                .foregroundStyle(AppColors.textPrimary)
            Spacer(minLength: 0)
        }
    }

    private func planButton(_ plan: ProPlan) -> some View {
        Button {
            Task { await purchaseService.purchase(plan) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.title)
                        .font(HandFont.body)
                    Text(plan.subtitle)
                        .font(HandFont.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(purchaseService.price(for: plan))
                        .font(HandFont.body)
                    Text(plan.periodLabel)
                        .font(HandFont.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(AppColors.hover, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(purchaseService.isLoading)
    }
}
