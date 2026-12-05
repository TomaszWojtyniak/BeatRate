import Analytics
import CoreApp
import Foundation
import IntrospectionKit
import Models
import SettingUseCases
import Testing
@testable import Onboarding

struct MusicPlayerPickerViewModelTests {
    private let useCases = StubSettingsUseCases()
    private let analytics: AnalyticsManager
    private let backend: StubAnalyticsBackend
    private let players = MusicPlayerManager(userDefaultsManager: UserDefaultsManager(
        defaults: UserDefaults(suiteName: "Players.\(UUID())")!))
    private let chosen = Chosen()

    init() {
        (analytics, backend) = makeAnalytics()
    }

    private func picker(_ mode: MusicPlayerPickerViewModel.Mode = .change) -> MusicPlayerPickerViewModel {
        MusicPlayerPickerViewModel(mode: mode, getSettings: useCases, setSettings: useCases, players: players,
                                   analytics: analytics) { [chosen] in chosen.count += 1 }
    }

    @Test(arguments: [(MusicPlayerPickerViewModel.Mode.onboarding, "onboarding"), (.change, "change")])
    func `the picker logs its screen view with its mode`(mode: MusicPlayerPickerViewModel.Mode, name: String) {
        _ = picker(mode)

        #expect(backend.logged(.screenView(.musicPlayerPicker, ["mode": name])))
    }

    @Test func `a player is saved only after it connects`() async {
        let picker = picker()

        picker.send(action: .choose(.appleMusic))
        #expect(picker.state.pending == .appleMusic)
        await picker.settled()

        #expect(useCases.savedPlayers == [.appleMusic])
        #expect(picker.state.current == .appleMusic)
        #expect(picker.state.pending == nil)
        #expect(chosen.count == 1)
        #expect(backend.logged(.musicPlayerSelected(player: "appleMusic", mode: "change")))
    }

    @Test(arguments: [(AppleMusicAccess.refused, false), (.denied, true)])
    func `a refused apple music keeps the old player and offers settings only when denied`(access: AppleMusicAccess,
                                                                                         offersSettings: Bool) async {
        players.set(.spotify, for: "u1")
        useCases.appleMusicConnect = .success(access)
        let picker = picker()

        picker.send(action: .choose(.appleMusic))
        await picker.settled()

        #expect(useCases.savedPlayers.isEmpty)
        #expect(picker.state.current == .spotify)
        #expect(picker.state.failure == .accessDenied(player: .appleMusic))
        #expect(picker.state.offersSettings == offersSettings)
        #expect(chosen.count == 0)
    }

    @Test func `a spotify session already connected skips the web flow`() async {
        useCases.spotifyAlreadyConnected = true
        let picker = picker()

        picker.send(action: .choose(.spotify))
        await picker.settled()

        #expect(useCases.spotifyConnectCount == 0)
        #expect(useCases.savedPlayers == [.spotify])
    }

    @Test func `spotify connects through the web flow when its session cannot be read`() async {
        useCases.spotifyStatusFails = true
        let picker = picker()

        picker.send(action: .choose(.spotify))
        await picker.settled()

        #expect(useCases.spotifyConnectCount == 1)
        #expect(useCases.savedPlayers == [.spotify])
    }

    @Test func `a refused spotify login keeps the old player`() async {
        useCases.spotifyConnect = .success(false)
        let picker = picker()

        picker.send(action: .choose(.spotify))
        await picker.settled()

        #expect(useCases.spotifyConnectCount == 1)
        #expect(picker.state.failure == .accessDenied(player: .spotify))
        #expect(!picker.state.offersSettings)
    }

    @Test func `a connect that throws shows the connect failure`() async {
        useCases.appleMusicConnect = .failure(StubError())
        let picker = picker()

        picker.send(action: .choose(.appleMusic))
        await picker.settled()

        #expect(picker.state.failure == .connect(player: .appleMusic))
        #expect(useCases.savedPlayers.isEmpty)
    }

    @Test func `a save that fails shows the save failure`() async {
        useCases.failsToSavePlayer = true
        let picker = picker()

        picker.send(action: .choose(.appleMusic))
        await picker.settled()

        #expect(picker.state.failure == .save)
        #expect(chosen.count == 0)
    }

    @Test func `a choice while another is connecting is ignored`() async {
        let picker = picker()

        picker.send(action: .choose(.appleMusic))
        picker.send(action: .choose(.spotify))
        await picker.settled()

        #expect(useCases.savedPlayers == [.appleMusic])
    }

    @Test func `a new choice clears the last failure`() async {
        useCases.appleMusicConnect = .success(.denied)
        let picker = picker()
        picker.send(action: .choose(.appleMusic))
        await picker.settled()

        useCases.appleMusicConnect = .success(.granted)
        picker.send(action: .choose(.appleMusic))

        #expect(picker.state.failure == nil)
        #expect(!picker.state.offersSettings)
    }

    // Settings pushes the picker by its view model, so the pop keeps showing it.
    @Test func `two pickers are two screens`() {
        let first = picker()

        #expect(first == first)
        #expect(first != picker())
        #expect(Set([first, first]).count == 1)
    }

    @Test func `opening settings is logged`() {
        let picker = picker()

        picker.send(action: .openSettings)

        #expect(backend.logged(.openSystemSettingsTap))
    }

    @Test func `the node lists every action and they reach the view model`() async {
        let picker = picker(.onboarding)
        let session = IntrospectionSession(root: picker)

        #expect(session.handle("ls").hasPrefix("PlayerPicker\n"))
        #expect(session.handle("ls").hasSuffix("actions Choose {player}, OpenSettings"))
        #expect(session.handle(#"do Choose {"player":"appleMusic"}"#) == "ok")
        await picker.settled()
        #expect(session.handle("do OpenSettings") == "ok")

        #expect(useCases.savedPlayers == [.appleMusic])
        #expect(backend.logged(.openSystemSettingsTap))
    }
}
