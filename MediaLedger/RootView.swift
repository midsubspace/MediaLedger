import SwiftUI
import SwiftData

struct RootView: View {
    var body: some View {
        TabView {
            NavigationStack { LedgerSummary() }
                .tabItem { Label("Home", systemImage: "house") }
            NavigationStack { LibraryView() }
                .tabItem { Label("Library", systemImage: "books.vertical") }
            NavigationStack { TrackerView() }
                .tabItem { Label("Tracker", systemImage: "play.circle") }
            NavigationStack { LedgerSummary(financial: true) }
                .tabItem { Label("Finances", systemImage: "chart.bar") }
            NavigationStack {
                Form {
                    Section("Metadata") { NavigationLink("Discover with TMDB") { DiscoveryView() } }
                    Section("About") {
                        LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.2")
                        LabeledContent("Build", value: Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "2")
                    }
                    Section("Development") { Text("Development build. Tap a title to manage ownership, viewing and purchases.") }
                }.navigationTitle("Settings")
            }.tabItem { Label("Settings", systemImage: "gear") }
        }
    }
}

struct LibraryView: View {
    @State private var search = ""
    @Query(sort: \MediaTitle.name) private var titles: [MediaTitle]
    @Query private var ownership: [Ownership]
    var body: some View {
        let ownedIDs = Set(ownership.map(\.titleID))
        let owned = titles.filter { ownedIDs.contains($0.id) && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)) }
        List(owned, id: \.id) { title in
            NavigationLink { TitleDetails(title: title) } label: { VStack(alignment: .leading) { Text(title.name); Text(title.kind).font(.caption).foregroundStyle(.secondary) } }
        }
        .overlay { if owned.isEmpty { ContentUnavailableView("No owned titles", systemImage: "film", description: Text("Add an owned title from Tracker.")) } }
        .navigationTitle("Library").searchable(text: $search)
    }
}

struct TrackerView: View {
    @State private var search = ""
    @Environment(\.modelContext) private var context
    @Query(sort: \MediaTitle.name) private var titles: [MediaTitle]
    @Query private var ownership: [Ownership]
    @State private var name = ""
    @State private var kind = "Movie"
    @State private var owned = false
    @State private var errorMessage = ""
    var body: some View {
        let ownedIDs = Set(ownership.map(\.titleID))
        List {
            Section("Add title") {
                TextField("Title", text: $name)
                Picker("Type", selection: $kind) { Text("Movie").tag("Movie"); Text("TV Show").tag("TV Show") }
                Toggle("Owned", isOn: $owned)
                Button("Add") { addTitle() }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if !errorMessage.isEmpty { Text(errorMessage).foregroundStyle(.red) }
            }
            Section("All tracked titles") {
                ForEach(titles.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }, id: \.id) { title in
                    NavigationLink { TitleDetails(title: title) } label: {
                        VStack(alignment: .leading) {
                            Text(title.name)
                            Text(ownedIDs.contains(title.id) ? "Owned" : "Unowned").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }.navigationTitle("Tracker").searchable(text: $search)
    }
    private func addTitle() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !titles.contains(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame && $0.kind == kind }) else {
            errorMessage = "A title with this name and type already exists."
            return
        }
        let title = MediaTitle(name: trimmed, kind: kind)
        context.insert(title)
        if owned { context.insert(Ownership(titleID: title.id)) }
        do { try context.save(); name = ""; owned = false; errorMessage = "" }
        catch { context.rollback(); errorMessage = "Could not save title: \(error.localizedDescription)" }
    }
}
