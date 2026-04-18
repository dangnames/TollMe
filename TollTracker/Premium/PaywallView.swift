import SwiftUI
import StoreKit

struct PaywallView: View {
    @EnvironmentObject private var storeKit: StoreKitManager
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPlan: String?
    @State private var isPurchasing = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 12) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(Color.tollGreen)

                    Text("Toll Tracker Premium")
                        .font(.title.weight(.bold))

                    Text("Unlock the full power of toll tracking")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 24)

                // Features
                VStack(alignment: .leading, spacing: 16) {
                    featureRow("chart.bar.fill", "Monthly & Yearly Views", "Track spending trends over time")
                    featureRow("briefcase.fill", "Business Trip Tagging", "Tag trips for tax purposes")
                    featureRow("square.and.arrow.up.fill", "CSV & PDF Export", "Export reports for your accountant")
                    featureRow("lightbulb.fill", "Savings Insights", "Find ways to reduce toll spending")
                }
                .padding()
                .background(Color.tollCardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // Plans
                VStack(spacing: 12) {
                    if let monthly = storeKit.monthlyProduct {
                        planCard(
                            product: monthly,
                            title: "Monthly",
                            subtitle: "\(monthly.displayPrice)/month",
                            isSelected: selectedPlan == monthly.id
                        )
                    } else {
                        planCard(
                            product: nil,
                            title: "Monthly",
                            subtitle: "$2.99/month",
                            isSelected: selectedPlan == "monthly"
                        )
                    }

                    if let yearly = storeKit.yearlyProduct {
                        planCard(
                            product: yearly,
                            title: "Yearly",
                            subtitle: "\(yearly.displayPrice)/year — Save 30%",
                            isSelected: selectedPlan == yearly.id,
                            badge: "Best Value"
                        )
                    } else {
                        planCard(
                            product: nil,
                            title: "Yearly",
                            subtitle: "$24.99/year — Save 30%",
                            isSelected: selectedPlan == "yearly",
                            badge: "Best Value"
                        )
                    }
                }

                Text("7-day free trial included")
                    .font(.caption)
                    .foregroundStyle(Color.tollGreen)

                // Purchase button
                Button(action: purchase) {
                    HStack {
                        if isPurchasing {
                            ProgressView()
                                .tint(.white)
                        }
                        Text("Start Free Trial")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.tollGreen)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(selectedPlan == nil || isPurchasing)

                if let error = errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                // Restore
                Button("Restore Purchases") {
                    Task { await storeKit.restorePurchases() }
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                // Legal
                Text("Subscription automatically renews. Cancel anytime in Settings.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
        .background(Color.tollDarkBackground)
        .onAppear {
            if let yearly = storeKit.yearlyProduct {
                selectedPlan = yearly.id
            } else {
                selectedPlan = "yearly"
            }
        }
    }

    private func featureRow(_ icon: String, _ title: String, _ subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.tollGreen)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func planCard(product: Product?, title: String, subtitle: String, isSelected: Bool, badge: String? = nil) -> some View {
        let planId = product?.id ?? title.lowercased()
        return Button {
            selectedPlan = planId
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(title)
                            .font(.headline)
                        if let badge {
                            Text(badge)
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.tollGreen)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                    }
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.tollGreen : .secondary)
                    .font(.title3)
            }
            .padding()
            .background(Color.tollCardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.tollGreen : .clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }

    private func purchase() {
        guard let planId = selectedPlan else { return }
        let product = storeKit.products.first { $0.id == planId }
        guard let product else { return }

        isPurchasing = true
        errorMessage = nil

        Task {
            do {
                let transaction = try await storeKit.purchase(product)
                if transaction != nil {
                    dismiss()
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            isPurchasing = false
        }
    }
}
