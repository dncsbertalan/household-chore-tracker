import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class ChoreRouter {
    var path = NavigationPath()

    func navigate(to route: ChoreRoute) {
        path.append(route)
    }
}

enum ChoreRoute: Hashable {
    case detail(UUID)
    case notification(choreId: UUID, approval: UUID?, request: UUID)
}

/// Screens opened from the Chores tab's list. They share its view model, so the list registers their destinations.
/// Pushed by value like every other screen in the stack: a view pushed by a destination closure breaks the
/// value-based links inside it, such as opening a chore.
enum ChoreListRoute: Hashable {
    case section(ChoreSection)
    case statistics
    case management
    case history
}
