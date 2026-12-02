import Analytics
import CoreApp
import CryptoKit
import FirebaseService
import Foundation
import IntrospectionKit
import LoginUseCases
import Testing
@testable import Login

struct LoginPromptViewModelTests {
    private let useCases = StubLoginUseCases()
    private let analytics: AnalyticsManager
    private let backend: StubAnalyticsBackend
    private let dismissals = Dismissals()
    private let crash = StubCrashBackend()
    private static let credential = AppleSignInCredential(user: "apple-1", identityToken: Data("token".utf8),
                                                          authorizationCode: nil, email: nil, fullName: nil)

    init() {
        (analytics, backend) = makeAnalytics()
    }

    private func prompt(_ reason: LoginPromptReason = .rating) async -> LoginPromptViewModel {
        let viewModel = LoginPromptViewModel(reason: reason, getLogin: useCases, setLogin: useCases, analytics: analytics,
                                             crashLogger: CrashLogger(backend: crash)) { [dismissals] in
            dismissals.count += 1
        }
        await viewModel.settled()
        return viewModel
    }

    @Test func `the nonce is hashed and ready before the button shows`() async {
        useCases.nonce = "abc"
        let viewModel = await prompt(.account)

        let expected = SHA256.hash(data: Data("abc".utf8)).map { String(format: "%02x", $0) }.joined()
        #expect(viewModel.state.hashedNonce == expected)
        #expect(viewModel.state.reason == .account)
        #expect(backend.logged(.screenView(.loginPrompt)))
    }

    @Test func `a successful sign-in hands the credential over and shows progress`() async {
        let viewModel = await prompt()

        viewModel.send(action: .signIn(Self.credential))
        #expect(viewModel.state.isSigningIn)
        await viewModel.settled()

        #expect(useCases.loggedInUsers == ["apple-1"])
        #expect(!viewModel.state.isSigningIn)
        #expect(viewModel.state.failure == nil)
    }

    @Test func `a second sign-in while one is running is ignored`() async {
        let viewModel = await prompt()

        viewModel.send(action: .signIn(Self.credential))
        viewModel.send(action: .signIn(Self.credential))
        await viewModel.settled()

        #expect(useCases.loggedInUsers.count == 1)
    }

    @Test func `a cancelled apple sheet is not an error`() async {
        let viewModel = await prompt()

        viewModel.send(action: .sheetFailed(.canceled))

        #expect(viewModel.state.failure == nil)
        #expect(backend.logged(.loginFailed(errorType: "canceled")))
        #expect(crash.recorded.isEmpty)
    }

    // The old view reported every failed Apple sheet but a cancel to Crashlytics.
    @Test func `a failed apple sheet reaches crashlytics`() async {
        let viewModel = await prompt()

        viewModel.send(action: .sheetFailed(.appleFailed))

        #expect(crash.recorded.count == 1)
        #expect(crash.recorded.first?.contains("appleFailed") == true)
    }

    @Test(arguments: [
        (SignInFailure.appleUnexpected, "apple_error"),
        (.appleIncomplete, "apple_error"),
        (.appleFailed, "apple_error"),
        (.appleOther, "apple_error"),
    ])
    func `an apple sheet failure is logged and shown`(failure: SignInFailure, errorType: String) async {
        let viewModel = await prompt()

        viewModel.send(action: .sheetFailed(failure))

        #expect(viewModel.state.failure == failure)
        #expect(backend.logged(.loginFailed(errorType: errorType)))
    }

    @Test(arguments: [
        (LoginUseCaseError.localStorageFailed as any Error, SignInFailure.localStorage, "local_storage_failed"),
        (LoginUseCaseError.authenticationFailed, .authentication, "authentication_failed"),
        (StubError(), .network, "unknown"),
    ] as [(any Error, SignInFailure, String)])
    func `each sign-in failure is logged with its type and shown`(error: any Error, failure: SignInFailure, errorType: String) async {
        useCases.loginError = error
        let viewModel = await prompt()

        viewModel.send(action: .signIn(Self.credential))
        await viewModel.settled()

        #expect(viewModel.state.failure == failure)
        #expect(!viewModel.state.isSigningIn)
        #expect(backend.logged(.loginFailed(errorType: errorType)))
    }

    @Test func `a shown failure can be dismissed`() async {
        let viewModel = await prompt()
        viewModel.send(action: .sheetFailed(.appleFailed))

        viewModel.send(action: .dismissFailure)

        #expect(viewModel.state.failure == nil)
    }

    @Test func `maybe later logs the tap and closes the prompt`() async {
        let viewModel = await prompt()

        viewModel.send(action: .maybeLater)
        await viewModel.settled()

        #expect(dismissals.count == 1)
        #expect(backend.logged(.loginMaybeLaterTap))
    }

    @Test func `opening the apple sheet is logged`() async {
        let viewModel = await prompt()

        viewModel.send(action: .appleSheetOpened)

        #expect(backend.logged(.signInAppleTap))
    }

    @Test func `the node lists every action and they reach the view model`() async {
        let viewModel = await prompt()
        let session = IntrospectionSession(root: viewModel)

        #expect(session.handle("ls").hasPrefix("LoginPrompt\n"))
        #expect(session.handle("ls").hasSuffix("actions SignIn, AppleSheetOpened, SheetFailed {failure}, DismissFailure, MaybeLater"))
        #expect(session.handle("do AppleSheetOpened") == "ok")
        #expect(session.handle(#"do SheetFailed {"failure":"appleFailed"}"#) == "ok")
        #expect(viewModel.state.failure == .appleFailed)
        #expect(session.handle("do DismissFailure") == "ok")
        #expect(session.handle("do SignIn") == "ok")
        await viewModel.settled()
        #expect(useCases.loggedInUsers == [LoginPromptViewModel.testCredential.user])
        #expect(session.handle("do MaybeLater") == "ok")
        await viewModel.settled()
        #expect(dismissals.count == 1)
    }
}
