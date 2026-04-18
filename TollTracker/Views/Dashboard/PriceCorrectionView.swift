import SwiftUI

struct PriceCorrectionView: View {
    let event: TollEventEntity
    @ObservedObject var viewModel: DashboardViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var correctedPriceText: String = ""
    @State private var showConfirmation = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    Text(event.gantryName)
                        .font(.title3.weight(.semibold))

                    Text(event.timestamp ?? Date(), style: .date)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Current Price")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack {
                            Text(viewModel.formatPrice(event.priceValue))
                                .font(.title2.weight(.bold))
                            Spacer()
                            Text(sourceLabel)
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.tollCardBackground)
                                .clipShape(Capsule())
                        }
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Correct Toll Tag Price")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        HStack {
                            Text("$")
                                .font(.title2.weight(.bold))
                                .foregroundStyle(Color.tollGreen)
                            TextField("0.00", text: $correctedPriceText)
                                .font(.title2.weight(.bold))
                                .keyboardType(.decimalPad)
                                .textFieldStyle(.plain)
                        }
                        .padding()
                        .background(Color.tollCardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding()
                .background(Color.tollDarkBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                if showConfirmation {
                    Label("Updated! This price will be used for future passes.", systemImage: "checkmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(Color.tollGreen)
                        .transition(.opacity)
                }

                Spacer()

                Button(action: submitCorrection) {
                    Text("Update Price")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(isValidPrice ? Color.tollGreen : Color.gray.opacity(0.3))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(!isValidPrice)
            }
            .padding()
            .background(Color.tollDarkBackground)
            .navigationTitle("Correct Price")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private var sourceLabel: String {
        switch event.gantry?.priceSource {
        case .api: return "From TollGuru API"
        case .seed: return "Built-in data"
        case .userCorrected: return "User reported"
        case .none: return "Unknown"
        }
    }

    private var isValidPrice: Bool {
        guard let price = Decimal(string: correctedPriceText), price > 0 else { return false }
        return true
    }

    private func submitCorrection() {
        guard let price = Decimal(string: correctedPriceText) else { return }
        viewModel.correctPrice(event: event, newPrice: price)
        withAnimation {
            showConfirmation = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            dismiss()
        }
    }
}
