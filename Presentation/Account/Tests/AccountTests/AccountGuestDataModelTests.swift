import Analytics
import CoreApp
import Testing
@testable import Account

@MainActor
struct AccountGuestDataModelTests {
    private let session = SessionManager()
    private let backend: StubAnalyticsBackend
    private let model: AccountGuestDataModel

    init() {
        let analytics: AnalyticsManager
        (analytics, backend) = makeAnalytics()
        model = AccountGuestDataModel(sessionManager: session, analyticsManager: analytics)
    }

    @Test func `sign in button raises the prompt and is tracked`() {
        model.requestLogin()

        #expect(session.isPresentingLoginPrompt)
        #expect(session.loginPromptReason == .account)
        #expect(backend.logged(.guestSignInTap))
    }
}
