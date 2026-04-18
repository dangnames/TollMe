import SwiftUI

struct ExportView: View {
    @StateObject private var viewModel = ExportViewModel()
    @EnvironmentObject private var storeKit: StoreKitManager
    @State private var showShareSheet = false

    var body: some View {
        NavigationStack {
            if !storeKit.isPremium {
                premiumRequired
            } else {
                exportForm
            }
        }
    }

    private var premiumRequired: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 48))
                .foregroundStyle(Color.tollGreen)
            Text("Export is a Premium Feature")
                .font(.title3.weight(.semibold))
            Text("Export your toll data as CSV or PDF for tax purposes and expense tracking.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            NavigationLink("Upgrade to Premium") {
                PaywallView()
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.tollGreen)
            Spacer()
        }
        .background(Color.tollDarkBackground)
        .navigationTitle("Export")
    }

    private var exportForm: some View {
        Form {
            Section("Date Range") {
                DatePicker("From", selection: $viewModel.startDate, displayedComponents: .date)
                DatePicker("To", selection: $viewModel.endDate, displayedComponents: .date)
            }
            .listRowBackground(Color.tollCardBackground)

            Section("Filter") {
                Picker("Show", selection: $viewModel.filter) {
                    ForEach(ExportFilter.allCases) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Color.tollCardBackground)

            Section("Format") {
                Picker("Format", selection: $viewModel.format) {
                    ForEach(ExportFormat.allCases) { format in
                        Text(format.rawValue).tag(format)
                    }
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Color.tollCardBackground)

            Section {
                HStack {
                    Text("Events")
                    Spacer()
                    Text("\(viewModel.eventCount())")
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text("Total")
                    Spacer()
                    Text(viewModel.formatPrice(viewModel.totalAmount()))
                        .foregroundStyle(Color.tollGreen)
                        .fontWeight(.semibold)
                }
            }
            .listRowBackground(Color.tollCardBackground)

            Section {
                Button(action: {
                    viewModel.export()
                    if viewModel.exportedURL != nil {
                        showShareSheet = true
                    }
                }) {
                    HStack {
                        Spacer()
                        if viewModel.isExporting {
                            ProgressView()
                        } else {
                            Label("Export \(viewModel.format.rawValue)", systemImage: "square.and.arrow.up")
                                .fontWeight(.semibold)
                        }
                        Spacer()
                    }
                }
                .foregroundStyle(Color.tollGreen)
                .listRowBackground(Color.tollCardBackground)
            }

            if let error = viewModel.exportError {
                Section {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
                .listRowBackground(Color.tollCardBackground)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.tollDarkBackground)
        .navigationTitle("Export")
        .sheet(isPresented: $showShareSheet) {
            if let url = viewModel.exportedURL {
                ShareSheet(items: [url])
            }
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
