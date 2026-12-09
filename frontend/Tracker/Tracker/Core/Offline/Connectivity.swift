import Observation

/// Whether the server can be reached, as the network monitor last reported it.
/// The data layer reads it to decide between fetching and serving saved data; screens use `AppState.isOnline`.
@Observable
@MainActor
final class Connectivity {
    var isOnline: Bool

    init(isOnline: Bool = true) {
        self.isOnline = isOnline
    }
}
