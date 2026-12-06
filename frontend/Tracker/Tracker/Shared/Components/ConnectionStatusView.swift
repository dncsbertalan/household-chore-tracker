//
//  ConnectionStatusView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 06..
//

import SwiftUI

struct ConnectionStatusView: View {
    let isOnline: Bool

    var color: Color { isOnline ? Theme.Colors.success : Theme.Colors.danger }
    var title: LocalizedStringKey {
        isOnline
            ? "profile.connection.connected" : "profile.connection.notConnected"
    }

    var body: some View {
        StatusBadge(title: title, systemImage: isOnline ? "wifi" : "wifi.slash", tint: color)
            .accessibilityIdentifier("profile.connectionStatus")
    }
}

#Preview {
    ConnectionStatusView(isOnline: true)
    ConnectionStatusView(isOnline: false)
}
