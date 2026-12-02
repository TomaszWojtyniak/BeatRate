//
//  MusicPlayerPickerViewModel.swift
//  Onboarding
//

import Analytics
import CoreApp
import Models
import Observation
import SettingUseCases

/// Choosing the main player. Picking one also connects it, and the choice is saved only
/// once it connected, so the user is never left on a player they cannot use (parity 20).
@Observable
public final class MusicPlayerPickerViewModel: ViewModel {
    public enum Mode: String, Encodable, Sendable {
        /// The first pick, before the tabs.
        case onboarding
        /// From Settings; it closes once the pick lands.
        case change
    }

    public enum Failure: Encodable, Equatable {
        case accessDenied(player: MusicPlayer)
        case connect(player: MusicPlayer)
        case save
    }

    public struct State: Encodable, Equatable {
        public var mode: Mode
        public var current: MusicPlayer?
        /// The player being connected; the cards are disabled meanwhile.
        public var pending: MusicPlayer?
        public var failure: Failure?
        /// Apple Music was refused earlier: only Settings can grant it now.
        public var offersSettings = false
    }

    public enum Action {
        case choose(MusicPlayer)
        /// The Settings button; the view opens the URL itself.
        case openSettings
    }

    enum Message {
        case viewAction(Action)
        case chosen(MusicPlayer)
        case failed(Failure, offersSettings: Bool)
    }

    public internal(set) var state: State
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?

    private let getSettings: any GetSettingsUseCaseProtocol
    private let setSettings: any SetSettingsUseCaseProtocol
    private let analytics: AnalyticsManager
    private let onChosen: () -> Void

    public init(mode: Mode, getSettings: any GetSettingsUseCaseProtocol, setSettings: any SetSettingsUseCaseProtocol,
                players: MusicPlayerManager, analytics: AnalyticsManager, onChosen: @escaping () -> Void) {
        state = State(mode: mode, current: players.current)
        self.getSettings = getSettings
        self.setSettings = setSettings
        self.analytics = analytics
        self.onChosen = onChosen
        analytics.log(.screenView(.musicPlayerPicker, ["mode": mode.rawValue]))
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    func update(state: inout State, message: Message) {
        switch message {
        case .viewAction(.choose(let player)):
            guard state.pending == nil else { return }
            analytics.log(.musicPlayerSelected(player: player.rawValue, mode: state.mode.rawValue))
            state.pending = player
            state.failure = nil
            state.offersSettings = false
            pending = Task { [setSettings] in
                do {
                    switch try await connect(player) {
                    case .granted:
                        do {
                            try await setSettings.setMainMusicPlayer(player)
                        } catch {
                            CrashLogger.log("Failed to set main music player: \(error)", to: .onboarding)
                            throw SaveFailed()
                        }
                        send(message: .chosen(player))
                    case .refused:
                        send(message: .failed(.accessDenied(player: player), offersSettings: false))
                    case .denied:
                        send(message: .failed(.accessDenied(player: player), offersSettings: true))
                    }
                } catch is SaveFailed {
                    send(message: .failed(.save, offersSettings: false))
                } catch {
                    // Spotify failures are preceded by detailed [SpotifyService] logs in the same report.
                    CrashLogger.report("Connect.\(player.rawValue)", "\(player.displayName) connect failed: \(error)", to: .onboarding)
                    send(message: .failed(.connect(player: player), offersSettings: false))
                }
            }
        case .chosen(let player):
            state.current = player
            state.pending = nil
            pending = Task { [onChosen] in onChosen() }
        case .failed(let failure, let offersSettings):
            state.pending = nil
            state.failure = failure
            state.offersSettings = offersSettings
        case .viewAction(.openSettings):
            analytics.log(.openSystemSettingsTap)
        }
    }

    private struct SaveFailed: Error {}

    private func connect(_ player: MusicPlayer) async throws -> AppleMusicAccess {
        switch player {
        case .appleMusic:
            // Unconditional: when access is already granted this returns at once with no
            // prompt, and it refreshes the stored subscription flag on the way.
            return try await setSettings.connectAppleMusic()
        case .spotify:
            // Short-circuited, unlike Apple Music: connecting runs the whole OAuth web flow.
            let alreadyConnected = (try? await getSettings.loadSpotifyStatus()) ?? false
            if alreadyConnected { return .granted }
            return try await setSettings.connectSpotify() ? .granted : .refused
        }
    }
}

/// Compared by identity: Settings pushes the picker by its view model, so the pop keeps
/// showing the picker after Core has closed it.
extension MusicPlayerPickerViewModel: Hashable {
    nonisolated public static func == (lhs: MusicPlayerPickerViewModel, rhs: MusicPlayerPickerViewModel) -> Bool {
        lhs === rhs
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}
