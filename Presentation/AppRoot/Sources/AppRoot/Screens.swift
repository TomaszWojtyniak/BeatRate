//
//  Screens.swift
//  AppRoot
//

import Analytics
import Composition
import Home
import HomeUseCases

/// Builds the screen for a route, with the dependencies it needs. A screen never pushes:
/// it calls `open`, and its stack adds the route this makes.
public struct Screens {
    let getHome: any GetHomeUseCaseProtocol
    let setHome: any SetHomeUseCaseProtocol
    let analytics: AnalyticsManager
    let crashLogger: CrashLogger

    init(getHome: any GetHomeUseCaseProtocol, setHome: any SetHomeUseCaseProtocol, analytics: AnalyticsManager,
         crashLogger: CrashLogger) {
        self.getHome = getHome
        self.setHome = setHome
        self.analytics = analytics
        self.crashLogger = crashLogger
    }

    public init(graph: Graph) {
        self.init(getHome: graph.getHome, setHome: graph.setHome, analytics: graph.analytics, crashLogger: .shared)
    }

    func home(open: @escaping (Destination) -> Void) -> Route {
        .home(HomeViewModel(getHome: getHome, setHome: setHome, analytics: analytics, crashLogger: crashLogger,
                            openAlbum: { open(.album($0)) }, openSection: { open(.sectionGrid($0, source: .home)) }))
    }

    func route(_ destination: Destination, open: @escaping (Destination) -> Void) -> Route {
        switch destination {
        case .album(let album): .legacy(LegacyScreen(.album(album)))
        case .albumById(let id): .legacy(LegacyScreen(.albumById(id)))
        case .artist(let id): .legacy(LegacyScreen(.artist(id: id)))
        case .artistOfAlbum(let albumId): .legacy(LegacyScreen(.artistOfAlbum(albumId: albumId)))
        case .sectionGrid(let section, let source):
            .sectionGrid(SectionGridViewModel(title: .named(name: section.sectionName), analyticsName: section.analyticsName,
                                              albums: section.albums, source: source, analytics: analytics, open: open))
        }
    }
}
