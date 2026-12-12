import Foundation
import SwiftData

@Model final class MediaTitle {
    @Attribute(.unique) var id: UUID
    var name: String
    var kind: String
    var tmdbID: Int?
    init(name: String, kind: String) {
        self.id = UUID()
        self.name = name
        self.kind = kind
    }
}

@Model final class Ownership {
    @Attribute(.unique) var id: UUID
    var titleID: UUID
    var season: Int?
    var episode: Int?
    var quality: String?
    init(titleID: UUID) {
        self.id = UUID()
        self.titleID = titleID
    }
}

@Model final class ViewingEvent {
    @Attribute(.unique) var id: UUID
    var titleID: UUID
    var watchedAt: Date?
    var season: Int?
    var episode: Int?
    init(titleID: UUID, watchedAt: Date? = nil) {
        self.id = UUID()
        self.titleID = titleID
        self.watchedAt = watchedAt
    }
}

@Model final class Purchase {
    @Attribute(.unique) var id: UUID
    var titleID: UUID
    var amountMinorUnits: Int64
    var currency: String
    var purchasedAt: Date?
    init(titleID: UUID, amountMinorUnits: Int64, currency: String = "USD") {
        self.id = UUID()
        self.titleID = titleID
        self.amountMinorUnits = amountMinorUnits
        self.currency = currency
    }
}
