import SwiftUI
import SwiftData

struct TitleDetails: View {
    let title: MediaTitle
    @Environment(\.modelContext) private var context
    @Query private var ownership: [Ownership]
    @Query private var events: [ViewingEvent]
    @Query private var purchases: [Purchase]
    @State private var season = 1
    @State private var episode = 1
    @State private var quality = "HDX"
    @State private var amount = ""
    @State private var date = Date()
    @State private var unknownDate = false
    @State private var error = ""
    @AppStorage("favoriteIDs") private var favoriteIDs = ""
    @State private var notes = ""
    @State private var rating = 0
    private var key: String { title.id.uuidString }
    private var favorite: Bool { favoriteIDs.split(separator: ",").contains { String($0) == key } }
    var body: some View {
        Form {
            Section("Title") {
                Text(title.kind)
                Toggle("Favorite", isOn: Binding(get: { favorite }, set: { value in
                    var ids = Set(favoriteIDs.split(separator: ",").map(String.init))
                    if value { ids.insert(key) } else { ids.remove(key) }
                    favoriteIDs = ids.sorted().joined(separator: ",")
                }))
                Picker("Rating", selection: $rating) {
                    Text("Unrated").tag(0)
                    ForEach(1...10, id: \.self) { Text("\($0)/10").tag($0) }
                }.onChange(of: rating) { _, value in UserDefaults.standard.set(value, forKey: "rating."+key) }
                TextEditor(text: $notes).frame(minHeight: 90)
                    .onChange(of: notes) { _, value in UserDefaults.standard.set(value, forKey: "notes."+key) }
            }
            if title.kind == "TV Show" {
                Section("Episode selection") {
                    Stepper("Season \(season)", value: $season, in: 0...100)
                    Stepper("Episode \(episode)", value: $episode, in: 1...1000)
                }
            }
            Section("Ownership") {
                Picker("Quality", selection: $quality) { ForEach(["SD","HDX","UHD"], id: \.self) { Text($0) } }
                Button("Add ownership") {
                    let s: Int? = title.kind == "TV Show" ? season : nil
                    let e: Int? = title.kind == "TV Show" ? episode : nil
                    guard !ownership.contains(where: { $0.titleID == title.id && $0.season == s && $0.episode == e && $0.quality == quality }) else { error = "Already owned"; return }
                    let item = Ownership(titleID: title.id)
                    item.season = s; item.episode = e; item.quality = quality
                    context.insert(item); save()
                }
                ForEach(ownership.filter { $0.titleID == title.id }, id: \.id) { item in
                    HStack {
                        Text(item.season.map { "S\($0) E\(item.episode ?? 0)" } ?? "Title")
                        Spacer()
                        Text(item.quality ?? "Unknown")
                    }
                }
            }
            Section("Viewing history") {
                Toggle("Unknown date", isOn: $unknownDate)
                if !unknownDate { DatePicker("Watched", selection: $date) }
                Button("Log viewing") {
                    let item = ViewingEvent(titleID: title.id, watchedAt: unknownDate ? nil : date)
                    if title.kind == "TV Show" { item.season = season; item.episode = episode }
                    context.insert(item); save()
                }
                ForEach(events.filter { $0.titleID == title.id }, id: \.id) { item in
                    HStack {
                        Text(item.season.map { "S\($0) E\(item.episode ?? 0)" } ?? "Movie")
                        Spacer()
                        if let watched = item.watchedAt { Text(watched, style: .date) } else { Text("Unknown date") }
                    }.swipeActions { Button("Undo", role: .destructive) { context.delete(item); save() } }
                }
            }
            Section("Purchases") {
                TextField("Amount in USD", text: $amount).keyboardType(.decimalPad)
                Button("Record purchase") {
                    guard let value = Decimal(string: amount), value >= 0, value <= 1000000 else { error = "Invalid amount"; return }
                    let cents = NSDecimalNumber(decimal: value * 100).rounding(accordingToBehavior: NSDecimalNumberHandler(roundingMode: .plain, scale: 0, raiseOnExactness: false, raiseOnOverflow: false, raiseOnUnderflow: false, raiseOnDivideByZero: false)).int64Value
                    let item = Purchase(titleID: title.id, amountMinorUnits: cents)
                    item.purchasedAt = unknownDate ? nil : date
                    context.insert(item); save(); amount = ""
                }
                ForEach(purchases.filter { $0.titleID == title.id }, id: \.id) { item in
                    Text((Double(item.amountMinorUnits)/100).formatted(.currency(code: item.currency)))
                        .swipeActions { Button("Undo", role: .destructive) { context.delete(item); save() } }
                }
            }
            if !error.isEmpty { Text(error).foregroundStyle(.red) }
        }.navigationTitle(title.name)
            .onAppear { notes = UserDefaults.standard.string(forKey: "notes."+key) ?? ""; rating = UserDefaults.standard.integer(forKey: "rating."+key) }
    }
    private func save() {
        do { try context.save(); error = "" } catch { context.rollback(); self.error = error.localizedDescription }
    }
}

struct LedgerSummary: View {
    var financial = false
    @Query private var titles: [MediaTitle]
    @Query private var ownership: [Ownership]
    @Query private var events: [ViewingEvent]
    @Query private var purchases: [Purchase]
    var body: some View {
        List {
            if !financial {
                Section("Collection") {
                    LabeledContent("Tracked titles", value: String(titles.count))
                    LabeledContent("Owned titles", value: String(Set(ownership.map(\.titleID)).count))
                    LabeledContent("Viewing events", value: String(events.count))
                    LabeledContent("Distinct watched titles", value: String(Set(events.map(\.titleID)).count))
                }
            }
            Section("Spending") {
                LabeledContent("Recorded USD spending", value: (Double(purchases.filter { $0.currency == "USD" }.reduce(Int64(0)) { $0 + $1.amountMinorUnits })/100).formatted(.currency(code: "USD")))
                LabeledContent("Purchase records", value: String(purchases.count))
            }
            if financial {
                Section("Transactions") {
                    ForEach(purchases, id: \.id) { item in
                        LabeledContent(titles.first { $0.id == item.titleID }?.name ?? "Unknown title", value: (Double(item.amountMinorUnits)/100).formatted(.currency(code: item.currency)))
                    }
                }
            }
        }.navigationTitle(financial ? "Finances" : "Home")
    }
}
