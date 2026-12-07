import Foundation

nonisolated struct ChoreSuggestionRequest: Encodable, Sendable {
    /// An optional photo, sent inline as base64 because idempotent endpoints only accept JSON.
    struct Photo: Encodable, Sendable {
        let mimeType: String
        let data: String
    }

    let description: String
    let timeZoneIdentifier: String
    let photo: Photo?
}
