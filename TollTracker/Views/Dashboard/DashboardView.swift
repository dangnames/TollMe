import SwiftUI
import Charts

struct DashboardView: View {
    @StateObject private var viewModel = DashboardViewModel()
    @EnvironmentObject private var storeKit: StoreKitManager
    @EnvironmentObject private var tollDetection: TollDetectionService
    @State private var selectedPeriod: TimePeriod = .today
    @State private var correctionEvent: TollEventEntity?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    periodPicker
                    totalCard
                    contentForPeriod
                }
                .padding()
            }
            .background(Color.tollDarkBackground)
            .navigationTitle("Toll Tracker")
            .onAppear { viewModel.refresh() }
            .onChange(of: tollDetection.lastDetectedEvent) { _, _ in
                viewModel.refresh()
            }
            .sheet(item: $correctionEvent) { event in
                PriceCorrectionView(event: event, viewModel: viewModel)
            }
        }
    }

    private var periodPicker: some View {
        Picker("Period", selection: $selectedPeriod) {
            ForEach(TimePeriod.allCases) { period in
                Text(period.rawValue).tag(period)
            }
        }
        .pickerStyle(.segmented)
        .onChange(of: selectedPeriod) { _, _ in viewModel.refresh() }
    }

    private var totalCard: some View {
        VStack(spacing: 8) {
            Text(periodLabel)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(viewModel.formatPrice(currentTotal))
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .foregroundStyle(Color.tollGreen)

            if let comparison = comparisonText {
                Text(comparison)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(Color.tollCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private var contentForPeriod: some View {
        switch selectedPeriod {
        case .today:
            todayView
        case .week:
            weekView
        case .month:
            if storeKit.isPremium {
                monthView
            } else {
                premiumGate
            }
        case .year:
            if storeKit.isPremium {
                yearView
            } else {
                premiumGate
            }
        }
    }

    private var todayView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Today's Tolls")
                .font(.headline)
                .foregroundStyle(.primary)

            if viewModel.todayEvents.isEmpty {
                emptyState("No tolls detected today")
            } else {
                ForEach(viewModel.todayEvents, id: \.id) { event in
                    TollEventRow(event: event) {
                        correctionEvent = event
                    }
                }
            }
        }
    }

    private var weekView: some View {
        VStack(alignment: .leading, spacing: 16) {
            SpendingChartView(
                title: "This Week",
                data: viewModel.dailySpends.map { ($0.dayLabel, $0.amount) }
            )

            if let gantry = viewModel.mostExpensiveGantry {
                insightCard(
                    "Most expensive toll this month",
                    detail: "\(gantry.name): \(viewModel.formatPrice(gantry.total))"
                )
            }
        }
    }

    private var monthView: some View {
        VStack(alignment: .leading, spacing: 16) {
            SpendingChartView(
                title: "This Month",
                data: viewModel.weeklySpends.map { ($0.weekLabel, $0.amount) }
            )

            let diff = viewModel.monthTotal - viewModel.lastMonthTotal
            if diff != 0 {
                insightCard(
                    diff > 0
                        ? "You spent \(viewModel.formatPrice(diff)) more this month than last month"
                        : "You saved \(viewModel.formatPrice(abs(diff))) this month vs last month",
                    detail: "Last month: \(viewModel.formatPrice(viewModel.lastMonthTotal))"
                )
            }
        }
    }

    private var yearView: some View {
        VStack(alignment: .leading, spacing: 16) {
            SpendingChartView(
                title: "This Year",
                data: viewModel.monthlySpends.map { ($0.monthLabel, $0.amount) }
            )

            let monthCount = max(1, Calendar.current.component(.month, from: Date()))
            let avgMonthly = viewModel.yearTotal / Decimal(monthCount)
            insightCard(
                "Average monthly spend: \(viewModel.formatPrice(avgMonthly))",
                detail: "Year total: \(viewModel.formatPrice(viewModel.yearTotal))"
            )
        }
    }

    private var premiumGate: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.fill")
                .font(.largeTitle)
                .foregroundStyle(Color.tollGreen)
            Text("Upgrade to Premium")
                .font(.headline)
            Text("Unlock monthly and yearly views, business tagging, export, and more.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            NavigationLink("View Plans") {
                PaywallView()
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.tollGreen)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
        .background(Color.tollCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func insightCard(_ text: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text)
                .font(.subheadline.weight(.medium))
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.tollCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func emptyState(_ text: String) -> some View {
        Text(text)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
    }

    private var periodLabel: String {
        switch selectedPeriod {
        case .today: return "Today's Tolls"
        case .week: return "This Week"
        case .month: return "This Month"
        case .year: return "This Year"
        }
    }

    private var currentTotal: Decimal {
        switch selectedPeriod {
        case .today: return viewModel.todayTotal
        case .week: return viewModel.weekTotal
        case .month: return viewModel.monthTotal
        case .year: return viewModel.yearTotal
        }
    }

    private var comparisonText: String? {
        switch selectedPeriod {
        case .week:
            let diff = viewModel.weekTotal - viewModel.lastWeekTotal
            guard diff != 0 else { return nil }
            let sign = diff > 0 ? "+" : ""
            return "\(sign)\(viewModel.formatPrice(diff)) vs last week"
        case .month:
            let diff = viewModel.monthTotal - viewModel.lastMonthTotal
            guard diff != 0 else { return nil }
            let sign = diff > 0 ? "+" : ""
            return "\(sign)\(viewModel.formatPrice(diff)) vs last month"
        default:
            return nil
        }
    }
}

extension TollEventEntity: Identifiable {}
