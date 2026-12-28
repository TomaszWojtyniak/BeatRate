import Analytics
import CoreApp
import IntrospectionKit
import Models
import SpotifyService
import Testing
@testable import Settings

struct SettingsViewModelTests {
    private let splash = StubSplashUseCase()
    private let settings = StubSettingsUseCase()
    private let analytics: AnalyticsManager
    private let backend: StubAnalyticsBackend
    private let requests = SettingsRequests()

    init() {
        (analytics, backend) = makeAnalytics()
    }

    private func viewModel(isLoggedIn: Bool = true, player: MusicPlayer? = .appleMusic) -> SettingsViewModel {
        SettingsViewModel(isLoggedIn: isLoggedIn, player: player, getSplash: splash, getSettings: settings,
                          analytics: analytics,
                          present: { [requests] in requests.sheets.append($0) },
                          ask: { [requests] in requests.alerts.append($0) },
                          close: { [requests] in requests.closes += 1 })
    }

    @Test func `turning analytics off withdraws consent`() {
        analytics.setConsent(true)
        let viewModel = viewModel()
        #expect(viewModel.state.analyticsEnabled)

        viewModel.send(action: .setAnalytics(false))

        #expect(viewModel.state.analyticsEnabled == false)
        #expect(analytics.consent == false)
    }

    @Test(arguments: [
        (SpotifyConnectionState.needsReauth, true), (.notConnected, true),
        (.connected(premium: .premium), false), (.unavailable, false), (.notAllowlisted, false),
    ])
    func `an expired spotify session shows the notice`(connection: SpotifyConnectionState, expired: Bool) async {
        settings.spotifyStatus = .success(true)
        splash.spotifyConnection = connection

        let viewModel = viewModel()
        await viewModel.settled()

        #expect(viewModel.state.spotifyExpired == expired)
    }

    @Test(arguments: [Result<Bool, StubError>.success(false), .failure(StubError())])
    func `spotify that is not connected shows no notice`(status: Result<Bool, StubError>) async {
        settings.spotifyStatus = status
        splash.spotifyConnection = .needsReauth

        let viewModel = viewModel()
        await viewModel.settled()

        #expect(viewModel.state.spotifyExpired == false)
    }

    @Test(arguments: [(MusicPlayer.appleMusic, 0), (.spotify, 1)])
    func `a guest's settings ask about spotify only when it is their player`(player: MusicPlayer, loads: Int) async {
        let viewModel = viewModel(isLoggedIn: false, player: player)
        await viewModel.settled()

        #expect(settings.statusLoads == loads)
    }

    @Test func `a guest can change their player`() async {
        let viewModel = viewModel(isLoggedIn: false)

        viewModel.send(action: .changePlayer)
        await viewModel.settled()

        #expect(requests.sheets == [.playerPicker])
    }

    @Test func `a new player shows and the spotify notice follows it`() async {
        let viewModel = viewModel()
        await viewModel.settled()
        settings.spotifyStatus = .success(true)
        splash.spotifyConnection = .needsReauth

        viewModel.playerChanged(.spotify)
        await viewModel.settled()

        #expect(viewModel.state.player == .spotify)
        #expect(viewModel.state.spotifyExpired)
        #expect(settings.statusLoads == 2)
    }

    @Test func `logout asks to confirm and closes settings once done`() async {
        let viewModel = viewModel()

        viewModel.send(action: .logout)
        await viewModel.settled()
        #expect(requests.alerts == [.logoutConfirm])
        #expect(backend.logged(.logoutTap))
        #expect(splash.logoutCount == 0)

        viewModel.logoutConfirmed()
        #expect(viewModel.state.isLoggingOut)
        viewModel.logoutConfirmed()
        await viewModel.settled()

        #expect(splash.logoutCount == 1)
        #expect(requests.closes == 1)
        #expect(backend.logged(.logout))
        #expect(viewModel.state.isLoggingOut == false)
    }

    @Test func `a failed logout keeps settings open`() async {
        splash.failsToLogOut = true
        let viewModel = viewModel()

        viewModel.logoutConfirmed()
        await viewModel.settled()

        #expect(requests.closes == 0)
        #expect(backend.logged(.logout) == false)
        #expect(viewModel.state.isLoggingOut == false)
    }

    @Test func `a guest has no logout or deletion`() async {
        let viewModel = viewModel(isLoggedIn: false)

        viewModel.send(action: .logout)
        viewModel.send(action: .deleteAccount)
        viewModel.logoutConfirmed()
        await viewModel.settled()

        #expect(requests.sheets.isEmpty)
        #expect(requests.alerts.isEmpty)
        #expect(splash.logoutCount == 0)
    }

    @Test func `the node lists every action and they reach the view model`() async {
        let viewModel = viewModel()
        let node = IntrospectionSession(root: viewModel)

        #expect(node.handle("ls").hasPrefix("Settings\n"))
        #expect(node.handle("ls").hasSuffix("actions SetAnalytics {enabled}, ChangePlayer, Logout, DeleteAccount, Close"))
        for action in ["ChangePlayer", "DeleteAccount", "Logout", "Close"] {
            #expect(node.handle("do \(action)") == "ok")
            await viewModel.settled()
        }
        #expect(node.handle(#"do SetAnalytics {"enabled":true}"#) == "ok")

        #expect(requests.sheets == [.playerPicker, .deleteAccount])
        #expect(requests.alerts == [.logoutConfirm])
        #expect(requests.closes == 1)
        #expect(analytics.consent == true)
    }
}
