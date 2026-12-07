import SwiftUI

extension View {
    /// The app's scroll edge effect: a smooth, soft fade where scrolling content meets the navigation bar,
    /// toolbars and the tab bar. Every scrolling screen uses this, so the edges look the same everywhere.
    func smoothScrollEdges() -> some View {
        scrollEdgeEffectStyle(.soft, for: .all)
    }
}
