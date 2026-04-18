import SwiftUI

struct TripDetailView: View {
    let trip: TripEntity
    @ObservedObject var viewModel: TripViewModel
    @EnvironmentObject private var storeKit: StoreKitManager
    @EnvironmentObject private var tripTollResolver: TripTollResolver
    @State private var isRescanning = false
    @State private var rescanError: String?

    var body: some View {
        List {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Trip Total")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(viewModel.formatPrice(trip.totalTolls))
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.tollGreen)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Duration")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(viewModel.formatDuration(start: trip.startTime, end: trip.endTime))
                            .font(.headline)
                    }
                }
                .listRowBackground(Color.tollCardBackground)
            }

            if storeKit.isPremium {
                Section {
                    Toggle(isOn: Binding(
                        get: { trip.isBusiness },
                        set: { _ in viewModel.toggleBusiness(trip: trip) }
                    )) {
                        Label("Business Trip", systemImage: "briefcase.fill")
                    }
                    .tint(Color.tollGreen)
                    .listRowBackground(Color.tollCardBackground)
                }
            }

            Section {
                Button {
                    rescan()
                } label: {
                    HStack {
                        if isRescanning {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text(isRescanning ? "Scanning route…" : "Re-scan route for tolls")
                    }
                }
                .disabled(isRescanning || trip.waypoints.isEmpty || !TollGuruAPIKeyStore.isConfigured)
                .listRowBackground(Color.tollCardBackground)

                if trip.waypoints.isEmpty {
                    Text("No GPS trace recorded for this trip — nothing to scan.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.tollCardBackground)
                } else if !TollGuruAPIKeyStore.isConfigured {
                    Text("Add a TollGuru API key in Settings to enable toll detection.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .listRowBackground(Color.tollCardBackground)
                }

                if let rescanError {
                    Text(rescanError)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .listRowBackground(Color.tollCardBackground)
                }
            }

            Section("Tolls") {
                ForEach(trip.eventArray, id: \.id) { event in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.gantryName)
                                .font(.subheadline.weight(.medium))
                            Text(event.timestamp ?? Date(), style: .time)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(viewModel.formatPrice(event.priceValue))
                            .font(.system(.body, design: .rounded, weight: .semibold))
                            .foregroundStyle(Color.tollGreen)
                    }
                    .listRowBackground(Color.tollCardBackground)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.tollDarkBackground)
        .navigationTitle(viewModel.formatDate(trip.startTime))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func rescan() {
        guard !isRescanning else { return }
        isRescanning = true
        rescanError = nil
        Task {
            await tripTollResolver.rescan(trip: trip)
            await MainActor.run {
                isRescanning = false
                viewModel.refresh()
            }
        }
    }
}
