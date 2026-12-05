//
//  AlbumDetailsViewModel.swift
//  AlbumDetails
//

import Analytics
import CoreApp
import Foundation
import HomeUseCases
import Models
import Observation
import OSLog

/// One album: what it is, the user's rating with optimistic saves, its tracks and where
/// it plays. Opened with the album (feeds) or only its id (search), and it loads at once.
@Observable
public final class AlbumDetailsViewModel: ViewModel {
    public struct State: Encodable, Equatable {
        public enum Phase: String, Encodable { case loading, ready, failed }
        public var albumId: String
        public var phase: Phase
        public var album: AlbumModel?
        /// What the stars show.
        public var myRating: Double = 0
        /// What is stored; a failed save rolls the stars back to it.
        public var savedRating: Double = 0
        public var hasLoadedRating = false
        public var isLoggedIn: Bool
        public var player: MusicPlayer?
        /// Play-through is an account feature: nil for a guest.
        public var playUrl: URL?
        /// How many saves were asked for; a failure rolls back only the latest one.
        public var saves = 0
    }

    public enum Source {
        case album(AlbumModel)
        case albumId(String)
    }

    public enum Action {
        /// The stars' final value; 0 removes the rating.
        case rate(Double)
        case openArtist
        case toggleTracklist(expanded: Bool)
        case play
        case retry
    }

    enum Message {
        case viewAction(Action)
        case albumLoaded(AlbumModel)
        case albumFailed
        case ratingLoaded(Double?)
        case tracksLoaded(AlbumModel)
        case saved(Double, refreshed: AlbumModel?)
        case saveFailed(save: Int)
        case session(isLoggedIn: Bool)
        case player(MusicPlayer?)
    }

    public internal(set) var state: State
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?
    /// The save in flight. Saves run one after another, so their results come back in order.
    @ObservationIgnored var saving: Task<Void, Never>?

    private let details: any GetAlbumDetailsUseCaseProtocol
    private let albumById: any GetAlbumByIdUseCaseProtocol
    private let analytics: AnalyticsManager
    private let requestLogin: (LoginPromptReason) -> Void
    private let openArtist: (_ albumId: String) -> Void

    public init(source: Source, details: any GetAlbumDetailsUseCaseProtocol, albumById: any GetAlbumByIdUseCaseProtocol,
                session: SessionManager, players: MusicPlayerManager, analytics: AnalyticsManager,
                requestLogin: @escaping (LoginPromptReason) -> Void, openArtist: @escaping (_ albumId: String) -> Void) {
        self.details = details
        self.albumById = albumById
        self.analytics = analytics
        self.requestLogin = requestLogin
        self.openArtist = openArtist
        switch source {
        case .album(let album):
            state = State(albumId: album.id, phase: .ready, album: album, isLoggedIn: session.isLoggedIn,
                          player: players.current)
            state.playUrl = Self.playUrl(album: album, player: state.player, isLoggedIn: state.isLoggedIn)
            loadRatingAndTracks(album)
        case .albumId(let id):
            state = State(albumId: id, phase: .loading, isLoggedIn: session.isLoggedIn, player: players.current)
            loadAlbum(id)
        }
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    /// Signed in or out, told by the tab navigator (decision 12A).
    public func sessionChanged(isLoggedIn: Bool) { send(message: .session(isLoggedIn: isLoggedIn)) }

    /// The main player changed: restored after a sign-in, or picked in Settings.
    public func playerChanged(_ player: MusicPlayer?) { send(message: .player(player)) }

    func update(state: inout State, message: Message) {
        switch message {
        case .albumLoaded(let album):
            state.phase = .ready
            state.album = album
            state.playUrl = Self.playUrl(album: album, player: state.player, isLoggedIn: state.isLoggedIn)
            loadRatingAndTracks(album)
        case .albumFailed:
            state.phase = .failed
        case .viewAction(.retry):
            guard state.phase == .failed else { return }
            analytics.log(.retryTap(screen: .albumDetails))
            state.phase = .loading
            loadAlbum(state.albumId)
        case .ratingLoaded(let rating):
            state.myRating = rating ?? 0
            state.savedRating = rating ?? 0
            state.hasLoadedRating = true
        case .tracksLoaded(let album):
            state.album = album
        case .viewAction(.rate(let rating)):
            guard StarRatingScale.isValid(rating), let album = state.album else { return }
            guard state.isLoggedIn else {
                // A guest sees the stars but cannot rate: Core asks them to sign in.
                analytics.log(.rateLoginRequiredTap(albumId: state.albumId))
                pending = Task { [requestLogin] in requestLogin(.rating) }
                return
            }
            // Before the stored rating is known, or for what the stars already show, a save
            // would cost a write and an aggregate recompute for nothing.
            guard state.hasLoadedRating, rating != state.myRating else { return }
            state.myRating = rating
            state.saves += 1
            analytics.log(.rateAlbum(albumId: album.id, rating: rating))
            save(rating, number: state.saves, album: album)
        case .saved(let rating, let refreshed):
            // Saves come back in order, so the last one to arrive is what is stored.
            state.savedRating = rating
            if let refreshed { state.album = refreshed }   // the new average, from the cache
        case .saveFailed(let number):
            // An older save failing changes nothing the user still sees: a newer one follows it.
            guard number == state.saves else { return }
            state.myRating = state.savedRating
        case .session(let isLoggedIn):
            guard isLoggedIn != state.isLoggedIn else { return }
            state.isLoggedIn = isLoggedIn
            state.playUrl = state.album.flatMap { Self.playUrl(album: $0, player: state.player, isLoggedIn: isLoggedIn) }
            // A guest who signs in from the rating prompt stays here: show their own rating (decision 3A).
            if isLoggedIn, state.phase == .ready {
                state.hasLoadedRating = false
                loadRating(state.albumId)
            }
        case .player(let player):
            state.player = player
            state.playUrl = state.album.flatMap { Self.playUrl(album: $0, player: player, isLoggedIn: state.isLoggedIn) }
        case .viewAction(.openArtist):
            guard let album = state.album else { return }
            analytics.log(.albumArtistTap(albumId: album.id))
            let id = album.appleMusicAlbumData.id
            pending = Task { [openArtist] in openArtist(id) }
        case .viewAction(.toggleTracklist(let expanded)):
            analytics.log(.tracklistToggle(expanded: expanded))
        case .viewAction(.play):
            analytics.log(.openInPlayerTap(player: state.player?.rawValue ?? "unknown", albumId: state.albumId))
        }
    }

    private func loadAlbum(_ id: String) {
        pending = Task { [albumById] in
            do {
                send(message: .albumLoaded(try await albumById.fetchAlbum(id: id)))
            } catch {
                CrashLogger.report("AlbumDetails", "load \(id) failed: \(error)", to: .albumDetails)
                send(message: .albumFailed)
            }
        }
    }

    /// The rating first, for the stars; then the tracks, if the album came without them.
    private func loadRatingAndTracks(_ album: AlbumModel) {
        pending = Task { [details] in
            await readRating(album.id)
            guard album.appleMusicAlbumData.tracks?.isEmpty ?? true else { return }
            do {
                let full = try await details.fetchFullAlbum(albumId: album.id)
                if full.appleMusicAlbumData.tracks?.isEmpty ?? true {
                    CrashLogger.report("Tracklist", "album \(album.id): fetched but no tracks")
                }
                send(message: .tracksLoaded(full))
            } catch {
                CrashLogger.report("Tracklist", "album \(album.id) fetch failed: \(error)", to: .albumDetails)
            }
        }
    }

    private func loadRating(_ id: String) {
        pending = Task { await readRating(id) }
    }

    private func readRating(_ id: String) async {
        do {
            send(message: .ratingLoaded(try await details.getUserRating(albumId: id)))
        } catch {
            CrashLogger.log("Fetching user rating for \(id) failed: \(error)", to: .albumDetails)
            send(message: .ratingLoaded(nil))
        }
    }

    /// The task holds this view model, so a save finishes even after the screen is closed.
    private func save(_ rating: Double, number: Int, album: AlbumModel) {
        let previous = saving
        let metadata = (artist: album.appleMusicAlbumData.artist, title: album.appleMusicAlbumData.title)
        saving = Task { [details] in
            await previous?.value
            do {
                try await details.saveAlbumRating(albumId: album.id, rating: rating, albumMetadata: metadata)
                Logger.albumDetails.info("Successfully saved rating: \(rating)")
                let refreshed = try? await details.getUpdatedAlbum(albumId: album.id)
                send(message: .saved(rating, refreshed: refreshed ?? nil))
            } catch {
                CrashLogger.report("RateAlbum", "error saving album: \(error)", to: .albumDetails)
                send(message: .saveFailed(save: number))
            }
        }
    }

    static func playUrl(album: AlbumModel, player: MusicPlayer?, isLoggedIn: Bool) -> URL? {
        guard isLoggedIn else { return nil }
        let data = album.appleMusicAlbumData
        return switch player {
        case .spotify: SpotifyLink.search(title: data.title, artist: data.artist)
        case .appleMusic, .none: data.appleMusicUrl
        }
    }
}
