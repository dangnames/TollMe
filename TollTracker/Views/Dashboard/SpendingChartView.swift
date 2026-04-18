import SwiftUI
import Charts

struct SpendingChartView: View {
    let title: String
    let data: [(label: String, amount: Decimal)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)

            Chart {
                ForEach(Array(data.enumerated()), id: \.offset) { index, item in
                    BarMark(
                        x: .value("Period", item.label),
                        y: .value("Amount", NSDecimalNumber(decimal: item.amount).doubleValue)
                    )
                    .foregroundStyle(Color.tollGreen.gradient)
                    .cornerRadius(4)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisValueLabel {
                        if let amount = value.as(Double.self) {
                            Text("$\(Int(amount))")
                                .font(.caption2)
                        }
                    }
                    AxisGridLine()
                }
            }
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel()
                }
            }
            .frame(height: 200)
        }
        .padding()
        .background(Color.tollCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
