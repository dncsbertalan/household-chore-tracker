import SwiftUI

/// The one note shown next to anything that needs a connection while the device is offline.
struct OfflineFootnote: View {
    var body: some View {
        Label("Available when you're back online", systemImage: "wifi.slash")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }
}

#Preview {
    OfflineFootnote()
}
