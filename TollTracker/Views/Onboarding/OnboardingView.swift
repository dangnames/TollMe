import SwiftUI
import CoreLocation

struct OnboardingView: View {
    @ObservedObject var settingsVM: SettingsViewModel
    var locationService: LocationService
    @State private var currentStep = 0
    @State private var locationGranted = false
    @State private var notificationsGranted = false

    private let totalSteps = 4

    var body: some View {
        VStack(spacing: 0) {
            // Progress indicator
            HStack(spacing: 8) {
                ForEach(0..<totalSteps, id: \.self) { step in
                    Capsule()
                        .fill(step <= currentStep ? Color.tollGreen : Color.gray.opacity(0.3))
                        .frame(height: 4)
                }
            }
            .padding()

            Spacer()

            Group {
                switch currentStep {
                case 0: welcomeStep
                case 1: locationStep
                case 2: notificationStep
                case 3: commuteStep
                default: EmptyView()
                }
            }
            .transition(.asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            ))

            Spacer()

            Button(action: nextStep) {
                Text(currentStep == totalSteps - 1 ? "Get Started" : "Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.tollGreen)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .padding()
        }
        .background(Color.tollDarkBackground)
    }

    private var welcomeStep: some View {
        VStack(spacing: 24) {
            Image(systemName: "car.fill")
                .font(.system(size: 64))
                .foregroundStyle(Color.tollGreen)

            Text("Toll Tracker")
                .font(.largeTitle.weight(.bold))

            Text("See exactly what tolls are costing you.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 32)
    }

    private var locationStep: some View {
        VStack(spacing: 24) {
            Image(systemName: "location.fill")
                .font(.system(size: 64))
                .foregroundStyle(Color.tollGreen)

            Text("Location Access")
                .font(.title2.weight(.bold))

            Text("We need background location to record your drives and detect tolls. Trip history stays on your iPhone. If you add a TollGuru API key, sampled points from each trip's route are sent to TollGuru to identify tolls.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if locationGranted {
                Label("Location access granted", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.tollGreen)
            } else {
                Button("Allow Location Access") {
                    locationService.requestAlwaysAuthorization()
                    locationGranted = true
                }
                .buttonStyle(.bordered)
                .tint(Color.tollGreen)
            }
        }
        .padding(.horizontal, 32)
    }

    private var notificationStep: some View {
        VStack(spacing: 24) {
            Image(systemName: "bell.fill")
                .font(.system(size: 64))
                .foregroundStyle(Color.tollGreen)

            Text("Notifications")
                .font(.title2.weight(.bold))

            Text("Get notified each time you hit a toll.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if notificationsGranted {
                Label("Notifications enabled", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.tollGreen)
            } else {
                Button("Enable Notifications") {
                    Task {
                        let granted = await NotificationService.shared.requestAuthorization()
                        await MainActor.run {
                            notificationsGranted = granted
                        }
                    }
                }
                .buttonStyle(.bordered)
                .tint(Color.tollGreen)
            }
        }
        .padding(.horizontal, 32)
    }

    private var commuteStep: some View {
        VStack(spacing: 24) {
            Image(systemName: "road.lanes")
                .font(.system(size: 64))
                .foregroundStyle(Color.tollGreen)

            Text("Do You Commute on Toll Roads?")
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)

            Text("This helps us set up toll detection for your area.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 16) {
                Button("Yes") {
                    settingsVM.commutesTolls = true
                    // In v2: use current location to seed nearby toll gantries
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.tollGreen)

                Button("No") {
                    settingsVM.commutesTolls = false
                }
                .buttonStyle(.bordered)
                .tint(.secondary)
            }
        }
        .padding(.horizontal, 32)
    }

    private func nextStep() {
        if currentStep < totalSteps - 1 {
            withAnimation(.easeInOut(duration: 0.3)) {
                currentStep += 1
            }
        } else {
            settingsVM.hasCompletedOnboarding = true
        }
    }
}
