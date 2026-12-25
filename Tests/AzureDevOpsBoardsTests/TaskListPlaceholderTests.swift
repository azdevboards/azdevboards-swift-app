import XCTest
@testable import AzureDevOpsBoards

final class TaskListPlaceholderTests: XCTestCase {
    private func resolve(
        authenticating: Bool = false,
        authenticated: Bool = true,
        signInError: String? = nil,
        loading: Bool = false,
        loadError: String? = nil,
        hasItems: Bool = false
    ) -> TaskListPlaceholder? {
        TaskListPlaceholder.resolve(
            isAuthenticating: authenticating,
            isAuthenticated: authenticated,
            signInError: signInError,
            isLoading: loading,
            loadError: loadError,
            hasItems: hasItems
        )
    }

    func testSignedOutIsNeverReportedAsCaughtUp() {
        XCTAssertEqual(resolve(authenticated: false), .signedOut(message: nil))
        XCTAssertEqual(resolve(authenticated: false, signInError: "No token"), .signedOut(message: "No token"))
    }

    func testSignInAndLoadInProgress() {
        XCTAssertEqual(resolve(authenticating: true, authenticated: false), .signingIn)
        XCTAssertEqual(resolve(loading: true), .loading)
    }

    func testFailedLoadIsShown() {
        XCTAssertEqual(resolve(loadError: "Offline"), .loadFailed("Offline"))
    }

    func testRowsAndEmptyList() {
        XCTAssertNil(resolve(hasItems: true))
        XCTAssertEqual(resolve(), .noMatches)
    }
}
