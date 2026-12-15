import SwiftUI
import SwiftData

struct MainTabView: View {
    @Query private var facilities: [Facility]
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var location = LocationManager()
    @State private var search = ""
    @State private var category: ServiceType?
    @State private var mode = 0
    @State private var selected: Facility?
    @State private var crisis = false
    @State private var info = false
    var results: [Facility] { FacilityQuery.results(facilities, search: search, category: category, location: location.location) }
    private var showsBoth: Bool { widthClass == .regular && !typeSize.isAccessibilitySize }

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
                    Label {
                        Text("Offline directory · \(results.count) results")
                    } icon: {
                        Image(systemName: "externaldrive.fill").foregroundStyle(KernTheme.accentGreen)
                    }
                    Spacer()
                    if !showsBoth {
                        Picker("Display", selection: $mode) { Text("Map").tag(0); Text("List").tag(1) }
                            .pickerStyle(.segmented).frame(maxWidth: 136)
                    }
                    Button { location.request() } label: {
                        Image(systemName: "location.fill").foregroundStyle(KernTheme.interactiveTint)
                    }
                    .accessibilityLabel("Use my location to sort by distance")
                }.font(.caption).foregroundStyle(.secondary).padding(.horizontal).padding(.bottom, 8)
                if results.isEmpty {
                    ContentUnavailableView.search(text: search)
                } else {
                    GeometryReader { size in
                        let list = FacilityListView(facilities: results, location: location.location, selected: $selected)
                        let map = FacilityMapView(facilities: results, showsUserLocation: location.authorized,
                                                  selected: $selected, listIsVisible: showsBoth)
                        if #available(iOS 27.1, *), showsBoth, !size.reservedRegions(kind: .division).isEmpty {
                            ArrangementView { list } secondary: { map }
                                .arrangementViewStyle(.split)
                        } else {
                            HStack(spacing: 0) {
                                if showsBoth || mode == 1 {
                                    list.frame(width: showsBoth ? min(370, size.size.width * 0.43) : size.size.width)
                                }
                                if showsBoth { Divider() }
                                if showsBoth || mode == 0 { map }
                            }
                        }
                    }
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
                        .font(.subheadline.bold()).buttonStyle(.borderedProminent).tint(KernTheme.greenFill)
                }
            }
            .sheet(item: $selected) { FacilityDetailSheet(facility: $0) }
            .sheet(isPresented: $crisis) { CrisisHelpSheet() }
            .sheet(isPresented: $info) { DirectoryInfoSheet(count: facilities.count) }
            .task { location.request() }
            .onChange(of: scenePhase) { _, phase in if phase == .active && location.authorized { location.request() } }
        }.tint(KernTheme.interactiveTint)
    }
    private func chip(_ title: String, value: ServiceType?) -> some View {
        let selected = category == value
        let symbol = value?.symbolName ?? "square.grid.2x2.fill"
        return Button { category = value } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(selected ? KernTheme.green : KernTheme.accentGreen)
                Text(title).font(.subheadline.weight(.medium))
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(selected ? KernTheme.navy : KernTheme.chipUnselectedBackground, in: Capsule())
            .foregroundStyle(selected ? Color.white : Color.primary)
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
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
                    Label {
                        Text("\(count) facilities available offline")
                    } icon: {
                        Image(systemName: "externaldrive.fill").foregroundStyle(KernTheme.accentGreen)
                    }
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
                    Text("Call to confirm services, hours, eligibility, and walk-in availability. Confirm building or suite entrance before travel. Bundled information reviewed December 8, 2026.")
                }
            }.navigationTitle("Directory status")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }.tint(KernTheme.interactiveTint)
    }
}

#Preview { MainTabView().modelContainer(for: Facility.self, inMemory: true) }
