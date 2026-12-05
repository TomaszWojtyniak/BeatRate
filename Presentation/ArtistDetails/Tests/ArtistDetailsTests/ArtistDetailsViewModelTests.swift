import Analytics
import Foundation
import IntrospectionKit
import Models
import Testing
@testable import ArtistDetails

struct ArtistDetailsViewModelTests {
    private let useCase = StubArtistDetailsUseCase()
    private let analytics: AnalyticsManager
    private let backend: StubAnalyticsBackend
    private let opened = ArtistOpened()

    private static func album(_ id: String) -> AppleMusicAlbumData {
        AppleMusicAlbumData(id: id, title: "Album \(id)", artist: "Artist", coverUrl: nil, releaseDate: nil, genre: nil)
    }

    private static let artist = AppleMusicArtistData(
        id: "ar", name: "Artist", imageUrl: nil, genres: [], appleMusicUrl: nil,
        albums: [album("a1"), album("a2")], singles: [album("s1")], latestRelease: album("l1"))

    init() {
        (analytics, backend) = makeAnalytics()
    }

    private func viewModel(_ source: ArtistDetailsViewModel.Source = .artistId("ar")) -> ArtistDetailsViewModel {
        ArtistDetailsViewModel(source: source, getArtist: useCase, analytics: analytics,
                               openAlbum: { [opened] in opened.albums.append($0) },
                               openSection: { [opened] in opened.sections.append($0) })
    }

    private func loaded() async -> ArtistDetailsViewModel {
        useCase.artist = .success(Self.artist)
        let viewModel = viewModel()
        await viewModel.settled()
        return viewModel
    }

    @Test(arguments: [
        (ArtistDetailsViewModel.Source.artistId("ar"), "id:ar", #"{"artistId":"ar"}"#),
        (.albumId("al"), "album:al", #"{"albumId":"al"}"#),
    ])
    func `an artist loads by id or through an album`(source: ArtistDetailsViewModel.Source, lookup: String, shown: String) async {
        useCase.artist = .success(Self.artist)
        let viewModel = viewModel(source)
        #expect(viewModel.state.phase == .loading)
        #expect(viewModel.state.source == source)

        await viewModel.settled()

        #expect(viewModel.state.phase == .ready)
        #expect(viewModel.state.artist?.name == "Artist")
        #expect(useCase.lookups == [lookup])
        #expect(IntrospectionSession(root: viewModel).handle("ls").contains(#""source":\#(shown)"#))
    }

    @Test func `sections come latest release first, then albums, then singles`() async {
        let viewModel = await loaded()

        #expect(viewModel.state.sections.map(\.kind) == [.latestRelease, .albums, .singles])
        #expect(viewModel.state.sections.map { $0.albums.map(\.id) } == [["l1"], ["a1", "a2"], ["s1"]])
    }

    @Test func `empty groups get no section`() async {
        useCase.artist = .success(AppleMusicArtistData(id: "ar", name: "Artist", imageUrl: nil, genres: [],
                                                       appleMusicUrl: nil, albums: nil, singles: [], latestRelease: nil))
        let viewModel = viewModel()
        await viewModel.settled()

        #expect(viewModel.state.sections.isEmpty)
    }

    @Test func `a failed load shows the failure and retry logs and loads again`() async {
        let viewModel = viewModel()
        await viewModel.settled()
        #expect(viewModel.state.phase == .failed)

        useCase.artist = .success(Self.artist)
        viewModel.send(action: .retry)
        #expect(viewModel.state.phase == .loading)
        await viewModel.settled()

        #expect(viewModel.state.phase == .ready)
        #expect(backend.logged(.retryTap(screen: .artistDetails)))
    }

    @Test func `retry outside a failure is ignored`() async {
        let viewModel = await loaded()

        viewModel.send(action: .retry)

        #expect(viewModel.state.phase == .ready)
        #expect(useCase.lookups.count == 1)
    }

    @Test func `an album tapped on the artist logs its section and opens it`() async {
        let viewModel = await loaded()

        viewModel.send(action: .openAlbum(id: "a2"))
        await viewModel.settled()

        #expect(opened.albums.map(\.id) == ["a2"])
        #expect(backend.logged(.albumTap(source: .artist, albumId: "a2", section: "Albums")))
    }

    // The latest release is usually in Albums too: the tap is logged with the row it was in.
    @Test func `an album in two sections is logged with the row it was tapped in`() async {
        useCase.artist = .success(AppleMusicArtistData(id: "ar", name: "Artist", imageUrl: nil, genres: [],
                                                       appleMusicUrl: nil, albums: [Self.album("l1")],
                                                       latestRelease: Self.album("l1")))
        let viewModel = viewModel()
        await viewModel.settled()

        viewModel.send(action: .openAlbum(id: "l1", section: .albums))
        await viewModel.settled()

        #expect(opened.albums.map(\.id) == ["l1"])
        #expect(backend.logged(.albumTap(source: .artist, albumId: "l1", section: "Albums")))
    }

    @Test func `see all opens the section's grid`() async {
        let viewModel = await loaded()

        viewModel.send(action: .seeAll(.singles))
        await viewModel.settled()

        #expect(opened.sections.map(\.kind) == [.singles])
    }

    @Test(arguments: [ArtistDetailsViewModel.Action.openAlbum(id: "nope"), .seeAll(.latestRelease)])
    func `unknown albums and sections are ignored`(action: ArtistDetailsViewModel.Action) async {
        useCase.artist = .success(AppleMusicArtistData(id: "ar", name: "Artist", imageUrl: nil, genres: [],
                                                       appleMusicUrl: nil, albums: [Self.album("a1")]))
        let viewModel = viewModel()
        await viewModel.settled()

        viewModel.send(action: action)
        await viewModel.settled()

        #expect(opened.albums.isEmpty)
        #expect(opened.sections.isEmpty)
    }

    @Test func `the node lists every action and they reach the view model`() async {
        let viewModel = await loaded()
        let session = IntrospectionSession(root: viewModel)

        #expect(session.handle("ls").hasPrefix("ArtistDetails\n"))
        #expect(session.handle("ls").contains(#""source":{"artistId":"ar"}"#))
        #expect(session.handle("ls").hasSuffix("actions OpenAlbum {id}, SeeAll {section}, Retry"))
        #expect(session.handle(#"do OpenAlbum {"id":"l1"}"#) == "ok")
        #expect(session.handle(#"do SeeAll {"section":"albums"}"#) == "ok")
        #expect(session.handle(#"do SeeAll {"section":"eps"}"#).contains("error"))
        #expect(session.handle("do Retry") == "ok")
        await viewModel.settled()

        #expect(opened.albums.map(\.id) == ["l1"])
        #expect(opened.sections.map(\.kind) == [.albums])
    }

    @Test(arguments: [(ArtistSection.Kind.latestRelease, "Latest Release"), (.albums, "Albums"), (.singles, "Singles & EPs")])
    func `sections keep their analytics names`(kind: ArtistSection.Kind, name: String) {
        #expect(kind.analyticsName == name)
    }
}
