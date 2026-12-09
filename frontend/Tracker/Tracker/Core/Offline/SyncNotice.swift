import Foundation

/// Tells the user an offline change didn't make it to the server, and why. Shown until dismissed.
nonisolated struct SyncNotice: Identifiable, Sendable, Equatable {
    let id = UUID()
    let choreTitle: String
    let reason: SyncDropReason
    /// Who completed the chore first, for `.completedByOther`.
    let otherMemberName: String?

    var message: String {
        switch reason {
        case .completedByOther:
            if let otherMemberName {
                String(localized: "\(otherMemberName) already completed \(choreTitle).")
            } else {
                String(localized: "Someone already completed \(choreTitle).")
            }
        case .alreadyStarted:
            String(localized: "\(choreTitle) was already started by someone else.")
        case .choreChanged:
            String(localized: "\(choreTitle) changed while you were offline, so your change wasn't saved.")
        case .removed:
            String(localized: "\(choreTitle) no longer exists.")
        case .notAllowed:
            String(localized: "You're no longer allowed to change \(choreTitle).")
        case .rejected(let detail):
            detail ?? String(localized: "The server didn't accept your change to \(choreTitle).")
        }
    }
}
