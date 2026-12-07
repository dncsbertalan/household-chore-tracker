import Foundation
import Observation
import UIKit

@Observable
@MainActor
final class ChoreAssistanceViewModel {
    var description = ""
    /// A photo of the task, already downscaled for upload.
    var photo: ChorePhoto?
    private(set) var suggestion: ChoreSuggestionResponse?
    private(set) var isGenerating = false
    var errorMessage: String?
    let household: HouseholdResponse
    @ObservationIgnored private let repository: any ChoreSuggestionRepositoryProtocol
    @ObservationIgnored private var lastInput: String?
    @ObservationIgnored private var key = UUID()
    init(household: HouseholdResponse, repository: any ChoreSuggestionRepositoryProtocol) {
        self.household = household; self.repository = repository
    }
    var canGenerate: Bool {
        let text = description.trimmingCharacters(in: .whitespacesAndNewlines)
        return !isGenerating && (!text.isEmpty || photo != nil) && text.utf16.count <= 2000
            && household.me.householdRole.permissions.contains(.choreCreate)
    }
    func generate() async {
        guard canGenerate else { return }
        let text = description.trimmingCharacters(in: .whitespacesAndNewlines)
        // A retry of the same input reuses the key, so the server can answer it from its receipt.
        let input = text + "|" + (photo?.id.uuidString ?? "")
        if lastInput != input { key = UUID(); lastInput = input }
        isGenerating = true; errorMessage = nil; suggestion = nil
        defer { isGenerating = false }
        do {
            let draft = try await repository.suggest(householdId: household.id, description: text, photo: photo?.jpeg,
                timeZone: TimeZone.current.identifier, idempotencyKey: key)
            try Task.checkCancellation()
            suggestion = draft
        } catch is CancellationError {
        } catch { errorMessage = error.localizedDescription }
    }
}

/// A photo attached to a chore request, with the JPEG that is uploaded and a preview to show.
struct ChorePhoto: Identifiable {
    let id = UUID()
    let preview: UIImage
    let jpeg: Data

    /// The server caps request bodies at 1 MiB, and base64 adds a third, so the JPEG stays well under that.
    private static let maxBytes = 600_000
    private static let maxSide: CGFloat = 1024

    /// Downscales and compresses an image for upload. Returns nil when it cannot be encoded small enough.
    init?(image: UIImage) {
        let scale = min(1, Self.maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        var quality: CGFloat = 0.75
        var data = resized.jpegData(compressionQuality: quality)
        while let current = data, current.count > Self.maxBytes, quality > 0.3 {
            quality -= 0.15
            data = resized.jpegData(compressionQuality: quality)
        }
        guard let data, data.count <= Self.maxBytes else { return nil }
        preview = resized
        jpeg = data
    }
}
