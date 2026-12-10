/// What the API layer needs from the session, without importing UI state.
abstract interface class SessionBridge {
  /// Returns the bearer token, or null when the user is not signed in.
  Future<String?> bearerToken();

  /// Called once per 401 so the app can drop the token and route to login.
  Future<void> handleUnauthorized();
}
