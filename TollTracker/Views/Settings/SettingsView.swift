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
                    Text("Toll Tracker sends the start, end, and a handful of intermediate points from each trip to TollGuru, which identifies which tolls fall on the most likely route. A free API key covers ~1000 trips per month.")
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
                        Text("All data stays on your device")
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
                    Text("Toll Tracker is designed with privacy as a core principle. All your toll and location data stays on your device. We never collect, store, or transmit your personal information.")

                    Text("Location Data")
                        .font(.headline)
                    Text("Location data is used solely to detect toll gantries as you drive. This data is processed on-device and is never sent to any server. Background location access is required to detect tolls while the app is not in the foreground.")

                    Text("Network Calls")
                        .font(.headline)
                    Text("After each trip ends, Toll Tracker sends the start, end, and up to ~18 intermediate lat/lng points from the trip to TollGuru, which identifies which tolls fall on the route. No account or device identifier is sent — only the coordinates. You can disable this by removing your API key in Settings.")

                    Text("Data Storage")
                        .font(.headline)
                    Text("All toll events, trip history, and price corrections are stored locally on your device using Core Data. You can delete all data at any time from the Settings screen.")

                    Text("Analytics & Tracking")
                        .font(.headline)
                    Text("Toll Tracker contains zero analytics, zero tracking, and zero third-party SDKs. We don't know who you are, where you drive, or how much you spend on tolls.")
                }
                .font(.body)
            }
            .padding()
        }
        .background(Color.tollDarkBackground)
    }
}
