import Foundation

extension OfflineSync {
    /// Follows the app session: opens the signed-in user's saved data (closing it when they sign out or another user
    /// signs in), restores their profile for offline launches, and sends waiting changes whenever the server can be
    /// reached. Call it whenever sign-in, connectivity or the app's foreground state changes.
    func update(state: AppState, tokenStore: any TokenStoreProtocol) async {
        guard state.isAuthenticated else {
            stop()
            return
        }

        if openedRevision != state.sessionRevision { stop() }
        guard let token = try? await tokenStore.load()?.accessToken,
              let userId = AccessTokenSubject.userId(from: token),
              state.isAuthenticated else { return }

        await start(userId: userId)
        openedRevision = state.sessionRevision
        if let user = rememberedUser() { state.restoreCurrentUser(user) }

        if state.isOnline { await syncNow() }
    }
}
