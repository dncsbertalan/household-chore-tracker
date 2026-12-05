//
//  ProfileView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 07..
//

import SwiftUI

struct ProfileView: View {
    @Environment(AppState.self) private var appState
    @Environment(ProfileRouter.self) private var router

    var body: some View {
        CurrentUserWrapperView()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { router.navigate(to: .language) } label: {
                        Label("app.language.selector", systemImage: "globe")
                    }
                }
            }
    }
}

#Preview {
    ProfileView()
        .environment(AppState())
        .environment(ProfileRouter())
}
