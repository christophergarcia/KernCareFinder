import SwiftUI
import SwiftData

struct MainTabView: View {
    @Query private var facilities: [Facility]
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @State private var location = LocationManager()
    @State private var search = ""
    @State private var category: ServiceType?
    @State private var mode = 0
    @State private var selected: Facility?
    @State private var crisis = false
    @State private var info = false
    var results: [Facility] { FacilityQuery.results(facilities, search: search, category: category, location: location.location) }
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        chip("All", value: nil)
                        ForEach(ServiceType.allCases) { chip($0.title, value: $0) }
                    }.padding(.horizontal).padding(.vertical, 8)
                }
                HStack {
                    Label("Offline directory · \(results.count) results", systemImage: "externaldrive.fill")
                    Spacer()
                    Button { location.request() } label: { Image(systemName: "location") }
                        .accessibilityLabel("Use my location to sort by distance")
                }.font(.caption).foregroundStyle(.secondary).padding(.horizontal).padding(.bottom, 8)
                if results.isEmpty {
                    ContentUnavailableView.search(text: search)
                } else if mode == 0 {
                    FacilityMapView(facilities: results, showsUserLocation: location.authorized, selected: $selected)
                } else {
                    FacilityListView(facilities: results, location: location.location, selected: $selected)
                }
                Text(location.message).font(.caption2).foregroundStyle(.secondary).padding(8)
            }
            .navigationTitle("Kern Care Finder")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Name, city, or ZIP")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { info = true } label: { Image(systemName: "info.circle") }.accessibilityLabel("Directory status and refresh")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Crisis Help", systemImage: "phone.fill") { crisis = true }
                        .font(.subheadline.bold()).buttonStyle(.borderedProminent).tint(.red)
                }
                ToolbarItem(placement: .principal) {
                    Picker("Display", selection: $mode) { Text("Map").tag(0); Text("List").tag(1) }
                        .pickerStyle(.segmented).frame(maxWidth: 160)
                }
            }
            .sheet(item: $selected) { FacilityDetailSheet(facility: $0) }
            .sheet(isPresented: $crisis) { CrisisHelpSheet() }
            .sheet(isPresented: $info) { DirectoryInfoSheet(count: facilities.count) }
            .onChange(of: scenePhase) { _, phase in if phase == .active && location.authorized { location.request() } }
        }.tint(.teal)
    }
    private func chip(_ title: String, value: ServiceType?) -> some View {
        Button { category = value } label: {
            Text(title).font(.subheadline.weight(.medium)).padding(.horizontal, 14).padding(.vertical, 10)
                .background(category == value ? Color.teal : Color(uiColor: .secondarySystemBackground), in: Capsule())
                .foregroundStyle(category == value ? Color.white : Color.primary)
        }.buttonStyle(.plain).accessibilityAddTraits(category == value ? .isSelected : [])
    }
}

struct DirectoryInfoSheet: View {
    let count: Int
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage(FacilityDataService.syncKey) private var lastSync = 0.0
    @State private var refreshing = false
    @State private var message: String?
    var body: some View {
        NavigationStack {
            Form {
                Section("Directory on this device") {
                    Label("\(count) facilities available offline", systemImage: "externaldrive.fill")
                    Text("Loaded from local cache. Search and facility details work without internet. Map imagery and directions may require a connection.")
                    if lastSync > 0 { Text("Last sync: \(Date(timeIntervalSince1970: lastSync).formatted())") }
                    else { Text("Last sync: never. Using bundled directory.") }
                    Button(refreshing ? "Refreshing…" : "Refresh Directory") {
                        refreshing = true
                        Task { @MainActor in
                            defer { refreshing = false }
                            do {
                                try await FacilityDataService.refresh(context: context)
                                lastSync = Date().timeIntervalSince1970
                                message = "Directory refreshed."
                            } catch { message = error.localizedDescription }
                        }
                    }.disabled(refreshing)
                    if let message { Text(message).accessibilityLabel(message) }
                }
                Section("Privacy") {
                    Text("No accounts, analytics, or personal health records. Location stays in memory and is used only for distance sorting and the map. Searches are not saved or sent to the directory server.")
                    Text("Apple Maps and your phone carrier handle directions and calls when you choose those actions.")
                }
                Section("Before you travel") {
                    Text("Call to confirm services, hours, eligibility, and walk-in availability. Pins are approximate. Bundled information reviewed December 6, 2026.")
                }
            }.navigationTitle("Directory status")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

#Preview { MainTabView().modelContainer(for: Facility.self, inMemory: true) }
