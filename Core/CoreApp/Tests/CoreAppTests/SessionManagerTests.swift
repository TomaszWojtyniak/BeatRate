import Testing
@testable import CoreApp

@MainActor
struct SessionManagerTests {
    private let session = SessionManager()

    @Test func `fresh install starts as a guest`() {
        #expect(!session.isLoggedIn)
    }

    @Test func `the login state follows the last update`() {
        session.update(isLoggedIn: true)
        #expect(session.isLoggedIn)

        session.update(isLoggedIn: false)
        #expect(!session.isLoggedIn)
    }

    @Test func `repeating the same login state keeps the unclaimed prompt`() {
        session.update(isLoggedIn: false)

        #expect(!session.isLoggedIn)
        #expect(session.claimAccountAutoPrompt())
    }

    @Test func `each prompt reason is its own sheet`() {
        #expect(LoginPromptReason.account.id != LoginPromptReason.rating.id)
        #expect(LoginPromptReason.rating.id == .rating)
    }

    @Test func `the account auto-prompt is claimed once per session`() {
        #expect(session.claimAccountAutoPrompt())
        #expect(!session.claimAccountAutoPrompt())
    }

    @Test func `a deliberate logout leaves no prompt to claim`() {
        session.userDidLogout()

        #expect(!session.claimAccountAutoPrompt())
    }

    @Test func `a signed-in user has no prompt to claim`() {
        session.update(isLoggedIn: true)

        #expect(!session.claimAccountAutoPrompt())
        session.update(isLoggedIn: false)
        #expect(session.claimAccountAutoPrompt())
    }
}
