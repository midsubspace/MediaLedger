import SwiftUI
import SwiftData

struct RootView: View {
    var body: some View {
        TabView {
            NavigationStack { ContentUnavailableView("MediaLedger", systemImage: "film.stack", description: Text("Your collection dashboard will appear here." )).navigationTitle("Home") }
                .tabItem { Label("Home", systemImage: "house") }
            NavigationStack { LibraryView() }
                .tabItem { Label("Library", systemImage: "books.vertical") }
            NavigationStack { TrackerView() }
                .tabItem { Label("Tracker", systemImage: "play.circle") }
            NavigationStack { ContentUnavailableView("Finances", systemImage: "chart.bar", description: Text("Planned for version 0.5.")).navigationTitle("Finances") }
                .tabItem { Label("Finances", systemImage: "chart.bar") }
            NavigationStack {
                Form {
                    Section("About") {
                        LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1")
                        LabeledContent("Build", value: Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1")
                    }
                    Section("Development") { Text("Foundation build. Metadata, viewing and financial tools are not yet implemented.") }
                }.navigationTitle("Settings")
            }.tabItem { Label("Settings", systemImage: "gear") }
        }
    }
}

struct LibraryView: View {
    @Query(sort: \MediaTitle.name) private var titles: [MediaTitle]
    @Query private var ownership: [Ownership]
    var body: some View {
        let ownedIDs = Set(ownership.map(\.titleID))
        let owned = titles.filter { ownedIDs.contains($0.id) }
        List(owned, id: \.id) { title in
            VStack(alignment: .leading) { Text(title.name); Text(title.kind).font(.caption).foregroundStyle(.secondary) }
        }
        .overlay { if owned.isEmpty { ContentUnavailableView("No owned titles", systemImage: "film", description: Text("Add an owned title from Tracker.")) } }
        .navigationTitle("Library")
    }
}

struct TrackerView: View {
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
            Section("Add test title") {
                TextField("Title", text: $name)
                Picker("Type", selection: $kind) { Text("Movie").tag("Movie"); Text("TV Show").tag("TV Show") }
                Toggle("Owned", isOn: $owned)
                Button("Add") { addTitle() }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if !errorMessage.isEmpty { Text(errorMessage).foregroundStyle(.red) }
            }
            Section("All tracked titles") {
                ForEach(titles, id: \.id) { title in
                    VStack(alignment: .leading) {
                        Text(title.name)
                        Text(ownedIDs.contains(title.id) ? "Owned" : "Unowned").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }.navigationTitle("Tracker")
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
