import SwiftUI
import SwiftData
import Security

enum MetadataKey {
    static let service = "com.midsubspace.medialedger.tmdb"
    static func read() -> String {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: "token", kSecReturnData as String: true]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
    static func save(_ token: String) -> Bool {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: "token"]
        if token.isEmpty { let status = SecItemDelete(query as CFDictionary); return status == errSecSuccess || status == errSecItemNotFound }
        let data = Data(token.utf8)
        let status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}
struct TMDBHit: Decodable, Identifiable {
    let id: Int
    let title: String?
    let name: String?
    let media_type: String?
    let release_date: String?
    let first_air_date: String?
    var label: String { title ?? name ?? "Unknown" }
    var kind: String { media_type == "tv" ? "TV Show" : "Movie" }
}
struct TMDBResponse: Decodable { let results: [TMDBHit] }
struct DiscoveryView: View {
    @Environment(\.modelContext) private var context
    @Query private var titles: [MediaTitle]
    @State private var token = ""
    @State private var query = ""
    @State private var results: [TMDBHit] = []
    @State private var message = ""
    @State private var loading = false
    @State private var owned = false
    var body: some View {
        List {
            Section("TMDB setup") {
                SecureField("API read access token", text: $token).textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Save token") { message = MetadataKey.save(token.trimmingCharacters(in: .whitespacesAndNewlines)) ? "Token saved" : "Keychain error" }
            }
            Section("Search") {
                TextField("Movie or TV show", text: $query)
                Toggle("Import as owned", isOn: $owned)
                Button("Search TMDB") { Task { await search() } }.disabled(loading || query.isEmpty)
                if loading { ProgressView() }
                if !message.isEmpty { Text(message) }
            }
            ForEach(results) { hit in
                Button {
                    guard !titles.contains(where: { $0.tmdbID == hit.id && $0.kind == hit.kind }) else { message = "Already imported"; return }
                    let item = MediaTitle(name: hit.label, kind: hit.kind)
                    item.tmdbID = hit.id
                    context.insert(item)
                    if owned { context.insert(Ownership(titleID: item.id)) }
                    do { try context.save(); message = "Imported "+hit.label } catch { context.rollback(); message = error.localizedDescription }
                } label: {
                    VStack(alignment: .leading) { Text(hit.label); Text(hit.kind+" • "+(hit.release_date ?? hit.first_air_date ?? "")).font(.caption) }
                }
            }
        }.navigationTitle("Discover").onAppear { token = MetadataKey.read() }
    }
    @MainActor private func search() async {
        loading = true
        defer { loading = false }
        message = ""
        var components = URLComponents(string: "https://api.themoviedb.org/3/search/multi")!
        components.queryItems = [URLQueryItem(name: "query", value: query), URLQueryItem(name: "include_adult", value: "false")]
        guard let url = components.url, !token.isEmpty else { message = "Enter a TMDB read access token"; return }
        var request = URLRequest(url: url)
        request.setValue("Bearer "+token.trimmingCharacters(in: .whitespacesAndNewlines), forHTTPHeaderField: "Authorization")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { message = "TMDB request failed"; return }
            results = try JSONDecoder().decode(TMDBResponse.self, from: data).results.filter { $0.media_type == "movie" || $0.media_type == "tv" }
            if results.isEmpty { message = "No results" }
        } catch { message = error.localizedDescription }
    }
}
