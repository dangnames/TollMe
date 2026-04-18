import SwiftUI

struct TollEventRow: View {
    let event: TollEventEntity
    let onCorrect: () -> Void

    private var timeFormatter: DateFormatter {
        let f = DateFormatter()
        f.timeStyle = .short
        return f
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(event.gantryName)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Text(timeFormatter.string(from: event.timestamp ?? Date()))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if event.isBusiness {
                        Text("Business")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.tollGreen.opacity(0.2))
                            .foregroundStyle(Color.tollGreen)
                            .clipShape(Capsule())
                    }

                    if event.gantry?.priceSource == .userCorrected {
                        Image(systemName: "pencil.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
            }

            Spacer()

            Text(formatPrice(event.priceValue))
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(Color.tollGreen)

            Button(action: onCorrect) {
                Image(systemName: "pencil")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding()
        .background(Color.tollCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func formatPrice(_ price: Decimal) -> String {
        DashboardViewModel.priceFormatter.string(from: price as NSDecimalNumber) ?? "$0.00"
    }
}
