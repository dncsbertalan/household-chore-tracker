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
