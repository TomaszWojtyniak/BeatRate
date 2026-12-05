import Analytics
import CoreApp
import IntrospectionKit
import Testing
@testable import Account

struct AccountGuestViewModelTests {
    private let session = SessionManager()
    private let analytics: AnalyticsManager
    private let backend: StubAnalyticsBackend
    private let requests = AccountRequests()

    init() {
        (analytics, backend) = makeAnalytics()
    }

    private func viewModel() -> AccountGuestViewModel {
        AccountGuestViewModel(session: session, analytics: analytics) { [requests] in requests.sheets.append($0) }
    }

    @Test func `signing in is logged and asks for the account prompt`() async {
        let viewModel = viewModel()

        viewModel.send(action: .signIn)
        await viewModel.pending?.value

        #expect(session.isPresentingLoginPrompt)
        #expect(session.loginPromptReason == .account)
        #expect(backend.logged(.guestSignInTap))
    }

    @Test func `the node lists every action and they reach the view model`() async {
        let viewModel = viewModel()
        let node = IntrospectionSession(root: viewModel)

        #expect(node.handle("ls").hasPrefix("AccountGuest\n"))
        #expect(node.handle("ls").hasSuffix("actions SignIn, OpenSettings"))
        #expect(node.handle("do OpenSettings") == "ok")
        await viewModel.pending?.value
        #expect(node.handle("do SignIn") == "ok")
        await viewModel.pending?.value

        #expect(requests.sheets == [.settings])
        #expect(session.isPresentingLoginPrompt)
    }
}
