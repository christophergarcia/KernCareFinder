import SwiftUI
import SwiftData

@main struct KernCareFinderApp: App {
    #if DEBUG || targetEnvironment(simulator)
    static let previewDirectory = ProcessInfo.processInfo.arguments.contains("-previewBundledDirectory")
    static let offlineTest = previewDirectory || ProcessInfo.processInfo.arguments.contains("-offlineDirectoryTest") ||
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    #else
    static let offlineTest = false
    #endif

    private let container: ModelContainer?
    private let startupError: String?
    init() {
        #if targetEnvironment(simulator)
        // Only the functional UI tests opt in. Performance tests use normal animations.
        if Self.offlineTest && ProcessInfo.processInfo.arguments.contains("-skipTestAnimations") {
            UIView.setAnimationsEnabled(false)
        }
        #endif
        do {
            let store = try Self.offlineTest
                ? ModelContainer(for: Facility.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
                : ModelContainer(for: Facility.self)
            store.mainContext.autosaveEnabled = false
            try FacilityDataService.seedIfEmpty(context: store.mainContext, records: Self.sampleDirectory)
            container = store; startupError = nil
        } catch { container = nil; startupError = error.localizedDescription }
    }
    var body: some Scene {
        WindowGroup {
            if let container {
                MainTabView().modelContainer(container)
            } else {
                StartupFailureView(message: startupError ?? "Please restart the app.")
            }
        }
    }
}

private struct StartupFailureView: View {
    let message: String
    @State private var crisis = false
    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                ContentUnavailableView("Directory unavailable", systemImage: "externaldrive.badge.exclamationmark", description: Text(message))
                Button("Crisis Help") { crisis = true }.buttonStyle(.borderedProminent).tint(KernTheme.greenFill)
            }.padding().sheet(isPresented: $crisis) { CrisisHelpSheet() }
        }
    }
}

private extension KernCareFinderApp {
    static var sampleDirectory: [FacilityRecord]? {
        #if DEBUG || targetEnvironment(simulator)
        guard offlineTest, !previewDirectory else { return nil }
        return (0..<120).map { index in
            FacilityRecord(
                id: "sample-\(index)", name: "Sample Center \(index)",
                serviceTypes: [ServiceType.allCases[index % ServiceType.allCases.count].rawValue],
                address: "\(index + 1) Sample Way", city: "Ash", zipCode: "93200",
                latitude: 35, longitude: -119, phone: "1-877-555-0199", hours: "Test hours",
                acceptsWalkIns: index.isMultiple(of: 2), notes: "Synthetic test record",
                lastUpdated: Date(timeIntervalSince1970: 1)
            )
        }
        #else
        return nil
        #endif
    }
}
