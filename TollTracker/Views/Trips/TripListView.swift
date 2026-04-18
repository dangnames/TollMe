import SwiftUI

struct TripListView: View {
    @StateObject private var viewModel = TripViewModel()
    @EnvironmentObject private var storeKit: StoreKitManager

    var body: some View {
        NavigationStack {
            List {
                if viewModel.trips.isEmpty {
                    ContentUnavailableView(
                        "No Trips Yet",
                        systemImage: "car.fill",
                        description: Text("Trips are automatically detected when you drive.")
                    )
                } else {
                    ForEach(viewModel.trips, id: \.id) { trip in
                        NavigationLink(destination: TripDetailView(trip: trip, viewModel: viewModel)) {
                            tripRow(trip)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.tollDarkBackground)
            .navigationTitle("Trips")
            .onAppear { viewModel.refresh() }
        }
    }

    private func tripRow(_ trip: TripEntity) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.formatDate(trip.startTime))
                    .font(.subheadline.weight(.medium))

                HStack(spacing: 8) {
                    Text(viewModel.formatDuration(start: trip.startTime, end: trip.endTime))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text("\(trip.tollCount) tolls")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if trip.isBusiness {
                        Text("Business")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.tollGreen.opacity(0.2))
                            .foregroundStyle(Color.tollGreen)
                            .clipShape(Capsule())
                    }
                }
            }

            Spacer()

            Text(viewModel.formatPrice(trip.totalTolls))
                .font(.system(.body, design: .rounded, weight: .bold))
                .foregroundStyle(Color.tollGreen)
        }
        .padding(.vertical, 4)
    }
}
