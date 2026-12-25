import SwiftUI

/// What the task list shows when it has no rows
enum TaskListPlaceholder: Equatable {
    case signingIn
    case signedOut(message: String?)
    case loading
    case loadFailed(String)
    case noMatches

    /// Returns nil when the list has rows to show
    static func resolve(
        isAuthenticating: Bool,
        isAuthenticated: Bool,
        signInError: String?,
        isLoading: Bool,
        loadError: String?,
        hasItems: Bool
    ) -> TaskListPlaceholder? {
        if !isAuthenticated {
            return isAuthenticating ? .signingIn : .signedOut(message: signInError)
        }
        if hasItems { return nil }
        if isLoading { return .loading }
        if let loadError { return .loadFailed(loadError) }
        return .noMatches
    }
}

struct TaskListPlaceholderView: View {
    let state: TaskListPlaceholder

    var body: some View {
        Group {
            switch state {
            case .signingIn:
                ProgressView("Signing in…")
            case .loading:
                ProgressView("Loading tasks…")
            case .signedOut(let message):
                ContentUnavailableView {
                    Label("Not Signed In", systemImage: "person.crop.circle.badge.xmark")
                } description: {
                    Text(message ?? "Sign in with the Azure CLI, then reopen the app.")
                        .textSelection(.enabled)
                } actions: {
                    SettingsLink {
                        Text("Open Settings…")
                    }
                }
            case .loadFailed(let message):
                ContentUnavailableView {
                    Label("Could Not Load Tasks", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                        .textSelection(.enabled)
                }
            case .noMatches:
                ContentUnavailableView {
                    Label("All caught up!", systemImage: "checkmark.circle")
                } description: {
                    Text("No tasks match your current filters")
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
