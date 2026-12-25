import SwiftUI
import SwiftData

struct MainTabView: View {
    @Query private var facilities: [Facility]
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var location = LocationManager()
    @State private var search = ""
    @State private var category: ServiceType?
    @State private var showMap = true
    @State private var selected: Facility?
    @State private var crisis = false
    @State private var info = false
    @State private var preferDistance = true
    @State private var showLocationStatus = false

    private var showsBoth: Bool {
        !KernCareFinderApp.offlineTest && widthClass == .regular && !typeSize.isAccessibilitySize
    }

    var body: some View {
        let results = FacilityQuery.results(facilities, search: search, category: category,
                                            location: preferDistance ? location.location : nil)
        NavigationStack {
            VStack(spacing: 0) {
                ServiceFilter(category: $category)
                directoryControls(count: results.count)
                if results.isEmpty {
                    ContentUnavailableView {
                        Label("No matching services", systemImage: "magnifyingglass")
                    } actions: {
                        Button("Clear search and filters") {
                            search = ""
                            category = nil
                        }
                    }
                } else {
                    directory(results)
                }
            }
            .navigationTitle("Kern Care Finder")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Name, city, or ZIP")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Directory status and refresh", systemImage: "info.circle") { info = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Crisis Help") { crisis = true }
                        .font(.subheadline.bold())
                        .buttonStyle(.borderedProminent)
                        .foregroundStyle(.white)
                        .tint(Color(red: 0.16, green: 0.32, blue: 0.08))
                }
            }
            .alert("Location unavailable", isPresented: $showLocationStatus) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(location.message)
            }
            .sheet(item: $selected) { FacilityDetailSheet(facility: $0) }
            .sheet(isPresented: $crisis) { CrisisHelpSheet() }
            .sheet(isPresented: $info) { DirectoryInfoSheet(count: facilities.count) }
            .task { location.request() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active && location.authorized { location.request() }
            }
        }
        .tint(KernTheme.interactiveTint)
    }

    private func directoryControls(count: Int) -> some View {
        let results = count == 1 ? "1 result" : "\(count) results"
        let byDistance = preferDistance && location.location != nil
        return HStack(spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    Text(results).fontWeight(.semibold)
                    Text("· Offline").foregroundStyle(KernTheme.secondaryText)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(results).fontWeight(.semibold)
                    Text("Offline").foregroundStyle(KernTheme.secondaryText)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: 44)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityLabel("Offline directory · \(results)")
            Spacer(minLength: 0)

            Menu {
                Picker("Sort results", selection: Binding(
                    get: { byDistance },
                    set: { newValue in
                        preferDistance = newValue
                        if newValue {
                            location.request()
                            showLocationStatus = KernCareFinderApp.offlineTest ||
                                location.status == .denied || location.status == .restricted
                        }
                    }
                )) {
                    Text("By city").tag(false)
                    Text("By distance").tag(true)
                }
                if byDistance { Text(location.message) }
            } label: {
                Label(byDistance ? "Distance" : "By city", systemImage: "arrow.up.arrow.down")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Sort results")
            .accessibilityValue(byDistance ? "By distance" : "By city")

            if !showsBoth {
                Button {
                    showMap.toggle()
                } label: {
                    Label(showMap ? "List" : "Map", systemImage: showMap ? "list.bullet" : "map")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(showMap ? "List" : "Map")
                .accessibilityHint(showMap ? "Show results in a list" : "Show results on the map")
            }
        }
        .labelStyle(DirectoryControlLabelStyle(compact: typeSize >= .xxLarge))
        .font(.subheadline)
        .padding(.horizontal, 20)
        .padding(.vertical, 4)
    }

    private func directory(_ results: [Facility]) -> some View {
        GeometryReader { size in
            let list = FacilityListView(facilities: results, location: preferDistance ? location.location : nil,
                                        selected: $selected)
            let map = FacilityMapView(facilities: results, showsUserLocation: location.authorized,
                                      selected: $selected, listIsVisible: showsBoth)
            if #available(iOS 27.1, *), showsBoth, !size.reservedRegions(kind: .division).isEmpty {
                ArrangementView { map } secondary: { list }
                    .arrangementViewStyle(.split)
            } else {
                HStack(spacing: 0) {
                    if showsBoth || showMap { map }
                    if showsBoth { Divider() }
                    if showsBoth || !showMap {
                        list.frame(width: showsBoth ? min(400, size.size.width * 0.46) : size.size.width)
                    }
                }
            }
        }
    }
}

private struct DirectoryControlLabelStyle: LabelStyle {
    let compact: Bool

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon
            if !compact { configuration.title }
        }
    }
}

private struct ServiceFilter: View {
    @Binding var category: ServiceType?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    filter(nil)
                    ForEach(ServiceType.allCases) { filter($0) }
                }
                .padding(.horizontal, 20)
            }
            .clipped()
            .overlay(alignment: .bottom) { Divider() }
            .sensoryFeedback(.selection, trigger: category)
            .onChange(of: category) { _, value in
                withAnimation(reduceMotion ? nil : .snappy) {
                    proxy.scrollTo(value?.id ?? "all", anchor: .center)
                }
            }
        }
    }

    private func filter(_ service: ServiceType?) -> some View {
        let isSelected = service == category
        return Button {
            category = service
        } label: {
            Text(service?.title ?? "All")
                .font(.body.weight(isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? KernTheme.interactiveTint : KernTheme.secondaryText)
                .frame(minWidth: 44, minHeight: 48)
                .overlay(alignment: .bottom) {
                    if isSelected {
                        Capsule().fill(KernTheme.interactiveTint).frame(height: 3)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .id(service?.id ?? "all")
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
