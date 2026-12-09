//
//  ProfileView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 07..
//

import SwiftUI

struct ProfileView: View {
    var body: some View {
        CurrentUserWrapperView()
    }
}

#Preview {
    ProfileView()
        .environment(AppState())
        .environment(ProfileRouter())
}
