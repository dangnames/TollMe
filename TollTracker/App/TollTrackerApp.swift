import SwiftUI

@main
struct TollTrackerApp: App {
    @StateObject private var coreData = CoreDataStack.shared
    @StateObject private var settingsVM = SettingsViewModel()
    @StateObject private var storeKit = StoreKitManager.shared
    @StateObject private var locationService: LocationService
    @StateObject private var tollDetectionService: TollDetectionService
    @StateObject private var tripDetectionService: TripDetectionService
    @StateObject private var tripTollResolver: TripTollResolver

    init() {
        let location = LocationService()
        let pricing = TollGuruAPI()
        let tollDetection = TollDetectionService(locationService: location, pricingAPI: pricing)
        let tripDetection = TripDetectionService(locationService: location, tollDetectionService: tollDetection)
        let resolver = TripTollResolver(pricingAPI: pricing, tollDetectionService: tollDetection)

        // When a trip ends, hand it to the resolver to fetch tolls along the route.
        tripDetection.tripEndedHandler = { [resolver] trip in
            Task { await resolver.resolveIfNeeded(trip: trip) }
        }

        _locationService = StateObject(wrappedValue: location)
        _tollDetectionService = StateObject(wrappedValue: tollDetection)
        _tripDetectionService = StateObject(wrappedValue: tripDetection)
        _tripTollResolver = StateObject(wrappedValue: resolver)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if settingsVM.hasCompletedOnboarding {
                    MainTabView()
                } else {
                    OnboardingView(settingsVM: settingsVM, locationService: locationService)
                }
            }
            .environment(\.managedObjectContext, coreData.viewContext)
            .environmentObject(storeKit)
            .environmentObject(tollDetectionService)
            .environmentObject(tripTollResolver)
            .preferredColorScheme(.dark)
            .task {
                seedGantriesIfNeeded()
                tollDetectionService.start()
                tripDetectionService.start()
            }
        }
    }

    private func seedGantriesIfNeeded() {
        let existingGantries = coreData.fetchAllGantries()
        guard existingGantries.isEmpty else { return }

        for seed in DFWSeedData.gantries {
            _ = coreData.createGantry(
                id: seed.id,
                name: seed.name,
                latitude: seed.latitude,
                longitude: seed.longitude,
                tollTagPrice: seed.tollTagPrice,
                priceSource: .seed
            )
        }
    }
}

struct MainTabView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Dashboard", systemImage: "gauge.with.dots.needle.33percent")
                }

            TripListView()
                .tabItem {
                    Label("Trips", systemImage: "car.fill")
                }

            ExportView()
                .tabItem {
                    Label("Export", systemImage: "square.and.arrow.up")
                }

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
        }
        .tint(Color.tollGreen)
    }
}

extension Color {
    static let tollGreen = Color(red: 0.0, green: 0.78, blue: 0.33)
    static let tollDarkBackground = Color(red: 0.07, green: 0.07, blue: 0.09)
    static let tollCardBackground = Color(red: 0.12, green: 0.12, blue: 0.15)
}
