//
//  SectionGridViewModel.swift
//  AppRoot
//

import Account
import Analytics
import ArtistDetails
import Models
import Observation

/// Every album of one section, opened from "See all" on Home, Account or an artist.
@Observable
public final class SectionGridViewModel: ViewModel {
    public struct State: Encodable, Equatable {
        /// What the grid is called; the view turns it into text.
        public enum Title: Encodable, Equatable {
            /// A section's own name, already in the user's language.
            case named(name: String)
            /// One of the account's sections.
            case account(kind: AccountSection.Kind)
            /// A group of an artist's discography.
            case artist(kind: ArtistSection.Kind)
        }

        public var title: Title
        public var analyticsName: String
        public var albums: [AlbumModel]
        public var source: AnalyticsScreen
    }

    public enum Action {
        case openAlbum(id: String)
    }

    enum Message {
        case viewAction(Action)
    }

    public internal(set) var state: State
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?
    private let analytics: AnalyticsManager
    private let open: (Destination) -> Void

    init(title: State.Title, analyticsName: String, albums: [AlbumModel], source: AnalyticsScreen,
         analytics: AnalyticsManager, open: @escaping (Destination) -> Void) {
        state = State(title: title, analyticsName: analyticsName, albums: albums, source: source)
        self.analytics = analytics
        self.open = open
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    func update(state: inout State, message: Message) {
        switch message {
        case .viewAction(.openAlbum(let id)):
            guard let album = state.albums.first(where: { $0.id == id }) else { return }
            analytics.log(.albumTap(source: .sectionGrid, albumId: id, section: state.analyticsName))
            pending = Task { [open] in open(.album(album)) }
        }
    }
}
