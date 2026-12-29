//
//  Screens.swift
//  AppRoot
//

import Account
import AccountUseCases
import AlbumDetails
import Analytics
import ArtistDetails
import ArtistUseCase
import Composition
import CoreApp
import Home
import HomeUseCases
import Login
import Onboarding
import SettingUseCases
import SplashUseCases
import Settings
import LoginUseCases
import Search
import SearchUse

/// Builds the screen for a route, with the dependencies it needs. A screen never pushes:
/// it calls `open`, and its stack adds the route this makes.
public struct Screens {
    let getHome: any GetHomeUseCaseProtocol
    let setHome: any SetHomeUseCaseProtocol
    let details: any GetAlbumDetailsUseCaseProtocol
    let albumById: any GetAlbumByIdUseCaseProtocol
    let getArtist: any GetArtistDetailsUseCaseProtocol
    let search: any GetSearchUseCaseProtocol
    let recents: any GetRecentAlbumsUseCaseProtocol
    let saveRecent: any SaveRecentAlbumUseCaseProtocol
    let clearRecents: any ClearRecentAlbumsUseCaseProtocol
    let searchDebounce: Duration
    let getLogin: any GetLoginUseCaseProtocol
    let setLogin: any SetLoginUseCaseProtocol
    let getSettings: any GetSettingsUseCaseProtocol
    let setSettings: any SetSettingsUseCaseProtocol
    let getSplash: any GetSplashUseCaseProtocol
    let getAccount: any GetAccountUseCaseProtocol
    let setAccount: any SetAccountUseCaseProtocol
    let getHomeShelves: any GetHomeShelvesUseCaseProtocol
    let onboarding: any OnboardingUseCaseProtocol
    let session: SessionManager
    let players: MusicPlayerManager
    let analytics: AnalyticsManager
    let crashLogger: CrashLogger
    /// Asks the app to show the sign-in prompt. `AppNavigator` points it at itself.
    var requestLogin: (LoginPromptReason) -> Void

    init(getHome: any GetHomeUseCaseProtocol, setHome: any SetHomeUseCaseProtocol,
         details: any GetAlbumDetailsUseCaseProtocol, albumById: any GetAlbumByIdUseCaseProtocol,
         getArtist: any GetArtistDetailsUseCaseProtocol, search: any GetSearchUseCaseProtocol,
         recents: any GetRecentAlbumsUseCaseProtocol, saveRecent: any SaveRecentAlbumUseCaseProtocol,
         clearRecents: any ClearRecentAlbumsUseCaseProtocol, searchDebounce: Duration = .milliseconds(500),
         getLogin: any GetLoginUseCaseProtocol, setLogin: any SetLoginUseCaseProtocol,
         getSettings: any GetSettingsUseCaseProtocol, setSettings: any SetSettingsUseCaseProtocol,
         getSplash: any GetSplashUseCaseProtocol,
         getAccount: any GetAccountUseCaseProtocol, setAccount: any SetAccountUseCaseProtocol,
         getHomeShelves: any GetHomeShelvesUseCaseProtocol, onboarding: any OnboardingUseCaseProtocol,
         session: SessionManager, players: MusicPlayerManager, analytics: AnalyticsManager, crashLogger: CrashLogger,
         requestLogin: @escaping (LoginPromptReason) -> Void = { _ in }) {
        self.requestLogin = requestLogin
        self.getHome = getHome
        self.setHome = setHome
        self.details = details
        self.albumById = albumById
        self.getArtist = getArtist
        self.search = search
        self.recents = recents
        self.saveRecent = saveRecent
        self.clearRecents = clearRecents
        self.searchDebounce = searchDebounce
        self.getLogin = getLogin
        self.setLogin = setLogin
        self.getSettings = getSettings
        self.setSettings = setSettings
        self.getSplash = getSplash
        self.getAccount = getAccount
        self.setAccount = setAccount
        self.getHomeShelves = getHomeShelves
        self.onboarding = onboarding
        self.session = session
        self.players = players
        self.analytics = analytics
        self.crashLogger = crashLogger
    }

    public init(graph: Graph) {
        self.init(getHome: graph.getHome, setHome: graph.setHome, details: graph.getAlbumDetails,
                  albumById: graph.getAlbumById, getArtist: graph.getArtistDetails, search: graph.getSearch,
                  recents: graph.getRecentAlbums, saveRecent: graph.saveRecentAlbum, clearRecents: graph.clearRecentAlbums,
                  getLogin: graph.getLogin, setLogin: graph.setLogin,
                  getSettings: graph.getSettings, setSettings: graph.setSettings, getSplash: graph.getSplash,
                  getAccount: graph.getAccount, setAccount: graph.setAccount,
                  getHomeShelves: graph.getHomeShelves, onboarding: graph.onboarding,
                  session: graph.session, players: graph.players,
                  analytics: graph.analytics, crashLogger: .shared)
    }

    func home(open: @escaping (Destination) -> Void) -> Route {
        .home(HomeViewModel(getHome: getHome, setHome: setHome, getShelves: getHomeShelves, players: players, analytics: analytics, crashLogger: crashLogger,
                            openAlbum: { open(.album($0)) }, openSection: { open(.sectionGrid($0, source: .home)) }))
    }

    /// The sign-in prompt; it closes through the navigator, which also closes it on sign-in.
    func loginPrompt(_ reason: LoginPromptReason, onDismiss: @escaping () -> Void) -> LoginPromptViewModel {
        LoginPromptViewModel(reason: reason, getLogin: getLogin, setLogin: setLogin, analytics: analytics,
                             crashLogger: crashLogger, onDismiss: onDismiss)
    }

    /// The first-run onboarding. Its last step is the sign-in prompt itself, on the page.
    func onboarding(onFinish: @escaping () -> Void) -> OnboardingViewModel {
        OnboardingViewModel(getSettings: getSettings, setSettings: setSettings, onboarding: onboarding, search: search,
                            analytics: analytics, debounce: searchDebounce,
                            requestLogin: { requestLogin(.returning) },
                            makeLogin: { loginPrompt(.onboarding, onDismiss: $0) }, onFinish: onFinish)
    }

    /// The account tab's first screen: the account, or the guest's invitation to sign in.
    func account(isLoggedIn: Bool, open: @escaping (Destination) -> Void,
                 present: @escaping (AppSheet) -> Void) -> Route {
        guard isLoggedIn else { return .accountGuest(AccountGuestViewModel(analytics: analytics, requestLogin: requestLogin, present: present)) }
        return .account(AccountViewModel(getAccount: getAccount, setAccount: setAccount, getLogin: getLogin, setLogin: setLogin,
                                         players: players, analytics: analytics, openAlbum: { open(.album($0)) },
                                         openSection: { open(.accountSection($0)) }, present: present))
    }

    /// The account's sheets: they start from the account's state and hand their result back to it.
    func accountSheet(_ sheet: AppSheet, of account: AccountViewModel, close: @escaping () -> Void) -> AnyObject? {
        switch sheet {
        case .favoritesManager:
            FavoritesManagerViewModel(initial: account.state.favorites, search: search, analytics: analytics,
                                      debounce: searchDebounce, onSave: { account.saveFavorites($0) }, close: close)
        case .editProfile:
            EditProfileViewModel(profile: account.state.profile,
                                 save: { await account.saveProfile(firstName: $0, lastName: $1) },
                                 editFavorites: { account.send(action: .manageFavorites(source: "edit_profile")) },
                                 close: close)
        case .favoritesShare:
            FavoritesShareViewModel(profile: account.state.profile, albums: account.state.favorites,
                                    analytics: analytics, close: close)
        case .settings, .playerPicker, .deleteAccount:
            nil
        }
    }

    /// Settings, for a guest or a signed-in user; its logout alert's Confirm comes back to it.
    func settings(present: @escaping (AppSheet) -> Void, ask: @escaping (AppAlert) -> Void,
                  close: @escaping () -> Void) -> SettingsViewModel {
        SettingsViewModel(isLoggedIn: session.isLoggedIn, player: players.current, getSplash: getSplash,
                          getSettings: getSettings, analytics: analytics, present: present, ask: ask, close: close)
    }

    /// The deletion sheet over settings; a deleted account signs out, which closes every sheet.
    func deleteAccount(close: @escaping () -> Void, onDeleted: @escaping () -> Void) -> DeleteAccountViewModel {
        DeleteAccountViewModel(getSplash: getSplash, analytics: analytics, close: close, onDeleted: onDeleted)
    }

    /// The player picker: onboarding before the tabs, or the change pushed on Settings.
    func playerPicker(_ mode: MusicPlayerPickerViewModel.Mode, onChosen: @escaping () -> Void) -> MusicPlayerPickerViewModel {
        MusicPlayerPickerViewModel(mode: mode, getSettings: getSettings, setSettings: setSettings, players: players,
                                   analytics: analytics, onChosen: onChosen)
    }

    /// Search asks the tab navigator for the clear-recents alert; the alert's Confirm comes back to it.
    func search(open: @escaping (Destination) -> Void, ask: @escaping (AppAlert) -> Void) -> Route {
        .search(SearchViewModel(search: search, recents: recents, saveRecent: saveRecent, clearRecents: clearRecents,
                                analytics: analytics, debounce: searchDebounce,
                                openAlbum: { open(.albumById($0)) }, openArtist: { open(.artist(id: $0)) },
                                askToClearRecents: { ask(.clearRecents) }))
    }

    func route(_ destination: Destination, open: @escaping (Destination) -> Void) -> Route {
        switch destination {
        case .album(let album): self.album(.album(album), open: open)
        case .albumById(let id): self.album(.albumId(id), open: open)
        case .artist(let id): artist(.artistId(id), open: open)
        case .artistOfAlbum(let albumId): artist(.albumId(albumId), open: open)
        case .accountSection(let section):
            .sectionGrid(SectionGridViewModel(title: .account(kind: section.kind),
                                              analyticsName: section.kind.analyticsName,
                                              albums: section.albums, source: .account, analytics: analytics, open: open))
        case .artistSection(let section):
            .sectionGrid(SectionGridViewModel(title: .artist(kind: section.kind), analyticsName: section.kind.analyticsName,
                                              albums: section.albums, source: .artistDetails, analytics: analytics,
                                              open: open))
        case .sectionGrid(let section, let source):
            .sectionGrid(SectionGridViewModel(title: .named(name: section.sectionName), analyticsName: section.analyticsName,
                                              albums: section.albums, source: source, analytics: analytics, open: open))
        }
    }

    private func artist(_ source: ArtistDetailsViewModel.Source, open: @escaping (Destination) -> Void) -> Route {
        .artist(ArtistDetailsViewModel(source: source, getArtist: getArtist, analytics: analytics,
                                       openAlbum: { open(.album($0)) }, openSection: { open(.artistSection($0)) }))
    }

    private func album(_ source: AlbumDetailsViewModel.Source, open: @escaping (Destination) -> Void) -> Route {
        .album(AlbumDetailsViewModel(source: source, details: details, albumById: albumById, session: session,
                                     players: players, analytics: analytics, requestLogin: requestLogin) {
            open(.artistOfAlbum(albumId: $0))
        })
    }
}
