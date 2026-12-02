//
//  ArtistDetailsViewModel.swift
//  ArtistDetails
//

import Analytics
import ArtistUseCase
import Models
import Observation
import OSLog

/// An artist and their discography, loaded at once by artist id (search) or through one
/// of their albums (album details).
@Observable
public final class ArtistDetailsViewModel: ViewModel {
    public enum Source: Encodable, Equatable {
        case artistId(String)
        case albumId(String)

        /// `{"artistId": "…"}` or `{"albumId": "…"}` in `ls`.
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            switch self {
            case .artistId(let id): try container.encode(["artistId": id])
            case .albumId(let id): try container.encode(["albumId": id])
            }
        }
    }

    public struct State: Encodable, Equatable {
        public enum Phase: String, Encodable { case loading, ready, failed }
        public var source: Source
        public var phase = Phase.loading
        public var artist: AppleMusicArtistData?
        public var sections: [ArtistSection] = []
    }

    public enum Action {
        /// An album tapped in a row; without the row (from `nc`), the first row holding it.
        case openAlbum(id: String, section: ArtistSection.Kind? = nil)
        case seeAll(ArtistSection.Kind)
        case retry
    }

    enum Message {
        case viewAction(Action)
        case loaded(AppleMusicArtistData)
        case loadFailed
    }

    public internal(set) var state: State
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?

    private let getArtist: any GetArtistDetailsUseCaseProtocol
    private let analytics: AnalyticsManager
    private let openAlbum: (AlbumModel) -> Void
    private let openSection: (ArtistSection) -> Void

    public init(source: Source, getArtist: any GetArtistDetailsUseCaseProtocol, analytics: AnalyticsManager,
                openAlbum: @escaping (AlbumModel) -> Void, openSection: @escaping (ArtistSection) -> Void) {
        state = State(source: source)
        self.getArtist = getArtist
        self.analytics = analytics
        self.openAlbum = openAlbum
        self.openSection = openSection
        load(source)
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    func update(state: inout State, message: Message) {
        switch message {
        case .loaded(let artist):
            state.phase = .ready
            state.artist = artist
            state.sections = Self.sections(of: artist)
        case .loadFailed:
            state.phase = .failed
        case .viewAction(.retry):
            guard state.phase == .failed else { return }
            analytics.log(.retryTap(screen: .artistDetails))
            state.phase = .loading
            load(state.source)
        case .viewAction(.openAlbum(let id, let kind)):
            guard let section = state.sections.first(where: { (kind == nil || $0.kind == kind) && $0.albums.contains { $0.id == id } }),
                  let album = section.albums.first(where: { $0.id == id }) else { return }
            analytics.log(.albumTap(source: .artist, albumId: id, section: section.kind.analyticsName))
            pending = Task { [openAlbum] in openAlbum(album) }
        case .viewAction(.seeAll(let kind)):
            guard let section = state.sections.first(where: { $0.kind == kind }) else { return }
            pending = Task { [openSection] in openSection(section) }
        }
    }

    private func load(_ source: Source) {
        pending = Task { [getArtist] in
            do {
                let artist = switch source {
                case .artistId(let id): try await getArtist.fetchArtist(byId: id)
                case .albumId(let id): try await getArtist.fetchArtist(forAlbumId: id)
                }
                send(message: .loaded(artist))
            } catch {
                Logger.artistDetails.error("Failed to load artist: \(error)")
                send(message: .loadFailed)
            }
        }
    }

    /// The discography in display order; empty groups get no section.
    private static func sections(of artist: AppleMusicArtistData) -> [ArtistSection] {
        let groups: [(ArtistSection.Kind, [AppleMusicAlbumData])] = [
            (.latestRelease, artist.latestRelease.map { [$0] } ?? []),
            (.albums, artist.albums ?? []),
            (.singles, artist.singles ?? []),
        ]
        return groups.filter { !$0.1.isEmpty }.map { kind, albums in
            ArtistSection(kind: kind, albums: albums.map { AlbumModel(id: $0.id, appleMusicAlbumData: $0, firebaseAlbumData: nil) })
        }
    }
}
