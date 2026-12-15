import SwiftUI
import SwiftData

@main struct KernCareFinderApp: App {
    private let container: ModelContainer?
    private let startupError: String?
    init() {
        do {
            let store = try ModelContainer(for: Facility.self)
            store.mainContext.autosaveEnabled = false
            try FacilityDataService.seedIfEmpty(context: store.mainContext)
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
