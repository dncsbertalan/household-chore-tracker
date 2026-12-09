import Foundation
import SwiftData

/// One cached server response saved on the device, so screens have data to show after a restart or while offline.
/// The response is kept as the JSON the app encoded; `kind` and `key` say which cache entry it belongs to.
@Model
final class CachedSnapshot {
    #Index<CachedSnapshot>([\.kind])

    /// `kind` and `key` together, so each cache entry is saved once.
    @Attribute(.unique) var id: String
    var kind: String
    var key: String
    var payload: Data
    var fetchedAt: Date

    init(kind: String, key: String, payload: Data, fetchedAt: Date) {
        self.id = Self.id(kind: kind, key: key)
        self.kind = kind
        self.key = key
        self.payload = payload
        self.fetchedAt = fetchedAt
    }

    static func id(kind: String, key: String) -> String { "\(kind)/\(key)" }
}
