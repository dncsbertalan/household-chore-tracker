import SwiftUI

extension View {
    /// The app's scroll edge effect: a smooth, soft fade where scrolling content meets the navigation bar.
    /// Only the top edge gets it by default, so screens with nothing pinned to the bottom (just the tab bar)
    /// don't fade their last rows. Pass `includingBottom: true` only on screens that pin real content to the
    /// bottom, such as a `safeAreaInset`/`safeAreaBar` action bar or status pill.
    func smoothScrollEdges(includingBottom: Bool = false) -> some View {
        scrollEdgeEffectStyle(.soft, for: includingBottom ? [.top, .bottom] : .top)
    }
}
