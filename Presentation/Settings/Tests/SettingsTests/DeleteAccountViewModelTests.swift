import Analytics
import CoreApp
import CryptoKit
import FirebaseService
import Foundation
import IntrospectionKit
import Testing
@testable import Settings

struct DeleteAccountViewModelTests {
    private let splash = StubSplashUseCase()
    private let analytics: AnalyticsManager
    private let backend: StubAnalyticsBackend
    private let requests = SettingsRequests()

    init() {
        (analytics, backend) = makeAnalytics()
    }

    private func viewModel() -> DeleteAccountViewModel {
        DeleteAccountViewModel(getSplash: splash, analytics: analytics,
                               close: { [requests] in requests.closes += 1 },
                               onDeleted: { [requests] in requests.deletions += 1 })
    }

    @Test func `the nonce is hashed for the apple request`() async {
        let viewModel = viewModel()
        await viewModel.settled()

        let expected = SHA256.hash(data: Data("nonce".utf8)).map { String(format: "%02x", $0) }.joined()
        #expect(viewModel.state.hashedNonce == expected)
    }

    @Test func `deleting the account needs a fresh apple sign-in`() async {
        let viewModel = viewModel()

        viewModel.send(action: .appleSheetOpened)
        viewModel.send(action: .reauthenticated(.cliTest))
        #expect(viewModel.state.isDeleting)
        viewModel.send(action: .reauthenticated(.cliTest))
        viewModel.send(action: .cancel)
        await viewModel.settled()

        #expect(splash.deletedCredentials == ["cli-user"])
        #expect(requests.deletions == 1)
        #expect(requests.closes == 0)
        #expect(backend.logged(.deleteAccountConfirm))
        #expect(backend.logged(.accountDeleted))
    }

    @Test func `a cancelled re-auth does not delete and shows no error`() async {
        let viewModel = viewModel()

        viewModel.send(action: .reauthFailed(.appleFailed))
        viewModel.send(action: .reauthFailed(.canceled))
        await viewModel.settled()

        #expect(viewModel.state.failure == nil)
        #expect(splash.deletedCredentials.isEmpty)
    }

    @Test(arguments: [SignInFailure.appleFailed, .appleUnexpected, .appleIncomplete, .appleOther, .authentication, .network])
    func `a failed re-auth asks to verify again`(failure: SignInFailure) {
        let viewModel = viewModel()

        viewModel.send(action: .reauthFailed(failure))

        #expect(viewModel.state.failure == .verification)
    }

    @Test func `a failed deletion shows the delete error and stays`() async {
        splash.failsToDeleteAccount = true
        let viewModel = viewModel()

        viewModel.send(action: .reauthenticated(.cliTest))
        await viewModel.settled()

        #expect(viewModel.state.failure == .deletion)
        #expect(viewModel.state.isDeleting == false)
        #expect(requests.deletions == 0)
        #expect(backend.logged(.accountDeleted) == false)
    }

    @Test func `the node lists every action and they reach the view model`() async {
        let viewModel = viewModel()
        let node = IntrospectionSession(root: viewModel)

        #expect(node.handle("ls").hasPrefix("DeleteAccount\n"))
        #expect(node.handle("ls").hasSuffix("actions AppleSheetOpened, Reauthenticated, ReauthFailed {failure}, Cancel"))
        #expect(node.handle("do AppleSheetOpened") == "ok")
        #expect(node.handle(#"do ReauthFailed {"failure":"appleFailed"}"#) == "ok")
        #expect(viewModel.state.failure == .verification)
        #expect(node.handle("do Cancel") == "ok")
        await viewModel.settled()
        #expect(node.handle("do Reauthenticated") == "ok")
        await viewModel.settled()

        #expect(requests.closes == 1)
        #expect(requests.deletions == 1)
    }
}
