import SwiftUI

struct SettingsView: View {
    @StateObject private var viewModel = SettingsViewModel()
    @EnvironmentObject private var storeKit: StoreKitManager
    @State private var showResetConfirmation = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    SecureField("TollGuru API key", text: $viewModel.tollGuruAPIKey)
                        .textContentType(.password)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    if viewModel.tollGuruAPIKey.isEmpty {
                        Label("No key configured — tolls can't be identified", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    } else {
                        Label("Key configured", systemImage: "checkmark.seal.fill")
                            .font(.caption)
                            .foregroundStyle(Color.tollGreen)
                    }

                    Link("Get a free API key at tollguru.com",
                         destination: URL(string: "https://tollguru.com/developers/get-api-key")!)
                        .font(.caption)
                } header: {
                    Text("Toll Detection")
                } footer: {
                    Text("With a key set, Toll Tracker sends the start, end, and up to 18 intermediate points of each trip, plus its start time, to TollGuru, which identifies the tolls on the most likely route. Without a key, nothing is sent. A free API key covers ~1000 trips per month.")
                }
                .listRowBackground(Color.tollCardBackground)

                Section("Subscription") {
                    if storeKit.isPremium {
                        Label("Premium Active", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(Color.tollGreen)
                    } else {
                        NavigationLink {
                            PaywallView()
                        } label: {
                            Label("Upgrade to Premium", systemImage: "star.fill")
                                .foregroundStyle(Color.tollGreen)
                        }
                    }
                }
                .listRowBackground(Color.tollCardBackground)

                #if DEBUG
                Section("Developer") {
                    Toggle("Use Mock Location", isOn: $viewModel.useMockLocation)
                        .tint(Color.tollGreen)

                    Button("Seed DFW Toll Data") {
                        MockLocationService.seedDFWGantries(coreData: CoreDataStack.shared)
                    }

                    Button("Simulate Commute") {
                        simulateCommute()
                    }
                }
                .listRowBackground(Color.tollCardBackground)
                #endif

                Section("Privacy") {
                    NavigationLink("Privacy Policy") {
                        PrivacyPolicyView()
                    }

                    HStack {
                        Image(systemName: "lock.shield.fill")
                            .foregroundStyle(Color.tollGreen)
                        Text("Trip history stays on your iPhone")
                            .font(.subheadline)
                    }
                }
                .listRowBackground(Color.tollCardBackground)

                Section("Data") {
                    Button("Reset All Data", role: .destructive) {
                        showResetConfirmation = true
                    }
                }
                .listRowBackground(Color.tollCardBackground)

                Section("About") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                            .foregroundStyle(.secondary)
                    }
                }
                .listRowBackground(Color.tollCardBackground)
            }
            .scrollContentBackground(.hidden)
            .background(Color.tollDarkBackground)
            .navigationTitle("Settings")
            .alert("Reset All Data?", isPresented: $showResetConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) {
                    viewModel.resetAllData()
                }
            } message: {
                Text("This will permanently delete all toll events, trips, and corrections. This cannot be undone.")
            }
        }
    }

    private func simulateCommute() {
        let mock = MockLocationService()
        MockLocationService.seedDFWGantries(coreData: CoreDataStack.shared)
        let detection = TollDetectionService(
            locationService: mock,
            pricingAPI: TollGuruAPI()
        )
        detection.start()
    }
}

struct PrivacyPolicyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Privacy Policy")
                    .font(.title.weight(.bold))

                Group {
                    Text("Your Privacy Matters")
                        .font(.headline)
                    Text("Toll Tracker is designed with privacy as a core principle. Your toll events and trip history are stored on your iPhone. The only location data that leaves your iPhone goes to TollGuru, and only if you add a TollGuru API key (see Network Calls).")

                    Text("Location Data")
                        .font(.headline)
                    Text("Location data is used to record your drives and detect tolls. Background location access is required to detect tolls while the app is not in the foreground. Your full GPS trace stays on your iPhone; only the sampled points described below are sent to TollGuru.")

                    Text("Network Calls")
                        .font(.headline)
                    Text("If you add a TollGuru API key, Toll Tracker sends the start, end, and up to 18 intermediate lat/lng points of a trip, plus the trip's start time, to TollGuru (apis.tollguru.com) when the trip ends or when you re-scan it. TollGuru uses them to identify the tolls on your route. If you pass a toll the app has no price for, it also sends that toll's location to TollGuru to look up the price. Requests include your TollGuru API key, which links them to your TollGuru account; no other account or device identifier is sent. TollGuru's privacy policy covers what it does with this data. Remove your API key in Settings to stop all TollGuru requests.")

                    Text("Data Storage")
                        .font(.headline)
                    Text("All toll events, trip history (including each trip's GPS trace), and price corrections are stored locally on your iPhone using Core Data. You can delete all data at any time from the Settings screen.")

                    Text("Analytics & Tracking")
                        .font(.headline)
                    Text("Toll Tracker contains zero analytics, zero tracking, and zero third-party SDKs. Apart from the TollGuru requests above, the app doesn't send your location, trips, or toll spending anywhere.")
                }
                .font(.body)
            }
            .padding()
        }
        .background(Color.tollDarkBackground)
    }
}
