# BeatRate → Reflex, faza 4: główna podróż (przeglądanie i ocena)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Cel:** Home, siatka sekcji, AlbumDetails i ArtistDetails są ViewModelami Reflex. Główna podróż (feed → album → ocena → nowa średnia, album → artysta → album) działa w `./cli`, w `nc` i palcem, a 4 DataModele znikają.

**Architektura:**
- Trasy na stosach trzymają ViewModele: `Route.home`, `.sectionGrid`, `.album`, `.artist`. Trasy legacy zostają tylko dla Search, Account i AccountGuest (faza 5).
- `Screens` w AppRoot buduje ViewModel dla celu nawigacji (`Destination`). Ekran nie nawiguje: z efektu woła `open(Destination)`, a stos dokłada trasę.
- Logika ekranu jest w targecie pakietu (`Home`, `AlbumDetails`, `ArtistDetails`), który buduje się na macOS. Widoki przechodzą do targetów `HomeUI`, `AlbumDetailsUI` i `ArtistDetailsUI` w `#if os(iOS)`, razem z katalogami tekstów.
- Zmiana sesji dochodzi do żywych ekranów albumu jako komunikat od `TabNavigator` (decyzja 12A).

**Stos:** jak w fazie 3. Swift 6.4.2, Xcode 27.2, SwiftPM, Swift Testing, Observation, Node 22.

**Spec:** `docs/superpowers/specs/2026-11-24-reflex-migration-design.md`, sekcje:
- „Faza 4”;
- przykłady 1–5 (pakiet po podziale, HomeViewModel, węzeł, widok, ocena z cofnięciem);
- lista parity, punkty 7–10;
- decyzje 12, 13, 14 oraz M3, M4 i M5.

Punkt 2 fazy 4 w specu (M9: `onSelect` zamiast `Binding<AlbumModel?>` w CoreUI) jest zrobiony w fazie 3: `grep -rn "Binding<AlbumModel" Core Presentation` jest pusty.

## Global Constraints

- Gałęzie zadań wycinamy z `feature/reflex-phase-4`, a ta powstaje z `feature/reflex` po merge'u #58. PR-y idą do `feature/reflex-phase-4` (memory: reflex-branching). Zanim wytniesz gałąź, sprawdź merge: `gh pr view 58 --json mergedAt`.
- Nowe pakiety tworzy użytkownik. W tej fazie nie ma nowych pakietów: dochodzą targety `…UI` w istniejących (jak `SplashUI`) i `.macOS(.v27)` w ich `platforms`.
- Wszystko z faz 2–3 nadal obowiązuje:
  - `.defaultIsolation(MainActor.self)`, bez flag upcoming;
  - `…UI` w `#if os(iOS)`, zależności iOS z `.when(platforms: [.iOS])`;
  - wewnętrzna kopia protokołu `ViewModel` w każdym module logiki;
  - `update` nie woła rodzica, stosu, `SessionManager.requestLogin` ani niczego, co czyta stan ViewModelu: to idzie z efektu (`Task`);
  - stan trzyma znaczenia, nie teksty (decyzja 13); `String(localized:)` tylko w `…UI`;
  - jedynym polem poza `State` jest uchwyt efektu `pending` (M5).
- Lokalny `@State` widoku tylko z listy decyzji 14: podgląd przeciągania gwiazdek, błysk „Zapisano” 1,4 s, kolory okładki z `ArtworkColors`, `openURL`.
- Zero zmian zachowania poza decyzjami tej fazy. Nazwy zdarzeń i parametry analityki zostają (`album_id`, `section`, `source`, `rating`, `expanded`, `player`). `screen_view` dalej z fokusu nawigacji (`Route.screenView`).
- Widoki z tokenów design systemu (`Core/CoreUI/DesignSystem.md`), wygląd bez zmian.
- Testy: Swift Testing, `Stub…`/`Fake…` w `<Pakiet>TestDoubles.swift`, nazwy w backtickach, bez globali i bez `Graph.current`.
- Po każdym zadaniu:
  - Xcode MCP `BuildProject` dla obu schematów (drugi przez `XcodeSwitchScheme`, potem powrót na `BeatRate Development`);
  - `./test` z dotkniętymi pakietami, a strażnik i podróże i tak idą zawsze;
  - pokrycie 100% linii w `Sources/<logika>` dotkniętych pakietów, luki nazwane.

## Review Focus

1. **Dwie oceny w locie:** użytkownik daje 8, potem 6, zanim pierwszy zapis wróci. Pierwszy zapis pada. Gwiazdki mają pokazać 6, a po sukcesie drugiego zapisu `savedRating == 6`. Cofnięcie dotyczy tylko najnowszego zapisu (M5). Test ``an older failed save does not roll back a newer rating`` (4.3).
2. **Zapis po zamknięciu ekranu (parity 9):** `goBack` w trakcie zapisu nie może go urwać. Po ponownym otwarciu albumu gwiazdki pokazują zapisaną wartość. Podróż `a rating saved while leaving the album is there when it opens again` (4.3, fixtura `db.slow`).
3. **Zmiana sesji pod ekranem albumu:** wylogowanie w Settings, gdy album jest na stosie innej zakładki. Przycisk odtwarzania znika, a `Rate` daje prompt zamiast zapisu. Test ``signing out reaches the albums on every stack`` (4.3).
4. **`do` z niepoprawnym wejściem przez `nc`:** `OpenAlbum` z id spoza feedu, `SeeAll` z nieznaną sekcją, `Rate {"rating": 11}` albo `-1`. `update` ignoruje to bez zapisu i bez pusha. Testy no-op w 4.1, 4.2 i 4.3.
5. **Home bez dostępu do Apple Music:** feed nie ładuje się za ekranem braku dostępu, a ładuje się, gdy dostęp wróci. Wcześniej `HomeView.task` nie startowało, bo widoku nie było. Test ``home loads on its first focus, not before`` (4.1).

## Decyzje fazy 4

Zatwierdzone 2026-11-30, wszystkie rekomendacje: 1B (Home ładuje się przy pierwszym fokusie), 2A (`SectionGridViewModel` w AppRoot), 3A (ocena wczytuje się od nowa po zalogowaniu na ekranie albumu), 4A (wykonanie natywne, przegląd przed każdym PR-em). Szczegóły na końcu, w „Pytaniach”.

## Gałęzie i PR-y

| PR | Gałąź (od `feature/reflex-phase-4`) | Zadania |
| --- | --- | --- |
| PR 1 | `task/reflex-home` | 4.1–4.2 |
| PR 2 | `task/reflex-album-artist` | 4.3–4.5 |
| PR fazy | `feature/reflex-phase-4` → `feature/reflex` | po G4 |

Na start każdego zadania wpis `Task 4.N: START <czas>` w ledgerze (`.superpowers/sdd/2026-11-30-reflex-phase-4/progress.md`): z tych wpisów liczymy koszt ekranu (G4).

---

## PR 1 · Home i siatka sekcji

### Task 4.1: `Destination`, `Screens` i `HomeViewModel`

**Pliki:**
- `Presentation/Home/Package.swift`:
  - `platforms: [.iOS(.v27), .macOS(.v27)]`;
  - produkty `Home` (logika) i `HomeUI` (widoki);
  - `Home`: `Analytics`, `CoreApp`, `IntrospectionKit`, `Models`, `HomeUseCases`;
  - `HomeUI`: `Home` + `CoreUI` (`.when(platforms: [.iOS])`);
  - bez `Composition`, `AlbumDetails` i `Account`.
- Utwórz w `Sources/Home/`: `ViewModel.swift` (kopia z AppRoot), `HomeViewModel.swift`, `HomeViewModel+Introspection.swift`.
- Przenieś do `Sources/HomeUI/`: `HomeView.swift` i `Resources/Localizable.xcstrings`. Usuń `HomeDataModel.swift` i `Tests/HomeTests/HomeDataModelTests.swift`.
- Utwórz: `Tests/HomeTests/HomeViewModelTests.swift`; `HomeTestDoubles.swift` na nowo (`StubGetHomeUseCase`, `StubSetHomeUseCase`, `StubAnalyticsBackend`).
- AppRoot:
  - `Destination.swift`: cele pushy;
  - `Screens.swift`: fabryka tras;
  - `Route.swift`: przypadek `.home(HomeViewModel)` i `screenView` dla niego;
  - `StackNavigator.swift`: akcja `.open(Destination)` zamiast `.open(LegacyScreen.Kind)`, a `Screens` w `init`;
  - `TabNavigator.swift`: korzeń home z `Screens`, fokus wołający `HomeViewModel.focused()`;
  - `StackNavigator+Introspection.swift`: `Route.home` daje węzeł ViewModelu, a nie `LegacyNode`;
  - `AppRootUI/StackView.swift`: `HomeView(viewModel:)`, pushe ekranów legacy przez `Destination`;
  - `Package.swift`: `AppRoot` zależy od `Home`, a `AppRootUI` od `HomeUI` (zamiast `Home`).
- `./test`: `Presentation/Home` w `PACKAGES`, `Presentation/Home/Sources` w `GUARDED`.
- Utwórz: `behavior/home.test.mjs` i fixturę `db.noSections.json` (`{"db": {"sections": null}}`).

**Interfejsy:**
- Produkuje:
  - `nonisolated public enum Destination: Equatable, Sendable`:
    - `.album(AlbumModel)`, `.albumById(String)`;
    - `.artist(id: String)`, `.artistOfAlbum(albumId: String)`;
    - `.sectionGrid(HomeSection, source: AnalyticsScreen)`.
  - `struct Screens`:
    - `init(graph: Graph)` oraz `init` z każdą zależnością osobno, dla testów;
    - `func route(_ destination: Destination, open: @escaping (Destination) -> Void) -> Route`;
    - `func home(open: @escaping (Destination) -> Void) -> Route`.
    - W tym zadaniu cele inne niż Home dają trasy legacy, jak dziś.
  - `public final class HomeViewModel: ViewModel`:
    - `init(getHome:setHome:analytics:crashLogger:open:)`;
    - `State { phase: Phase (.idle, .loading, .ready, .failed, .empty); sections: [HomeSection]; isRefreshing: Bool }`;
    - `Action { openAlbum(id: String), seeAll(section: String), refresh, retry }`;
    - `func focused()`: pierwszy fokus ładuje (decyzja 1B).
  - `Route.home(HomeViewModel)`: `Hashable` po tożsamości ViewModelu, `screenView == .screenView(.home)`.

- [ ] **Krok 1:** Testy `update` w `HomeViewModelTests` (nazwy i asercje):
  - ``home loads on its first focus, not before``: po `init` `phase == .idle` i zero wywołań `fetchHomeSections`; po `focused()` `phase == .ready`; drugie `focused()` nie pobiera ponownie;
  - ``loaded sections show the feed and an empty answer shows the empty state`` (parametryzowany: 1 sekcja → `.ready`, 0 → `.empty`);
  - ``a failed refresh keeps the feed on screen`` (parity 7): sekcje są, `.loadFailed` → `.ready`, sekcje bez zmian, `isRefreshing == false`;
  - ``a failed first load shows the failure``: `.loadFailed` bez sekcji → `.failed`;
  - ``refresh clears the cache, reloads and logs the pull`` (`clearCacheCount == 1`, `pull_to_refresh` z `screen: home`);
  - ``a cache that cannot be cleared still reloads``;
  - ``retry logs its tap and loads again``;
  - ``opening an album logs the tap with its section and opens it``: `open` dostaje `.album(album)`, zdarzenie `albumTap(source: .homeSection, albumId:, section: analyticsName)`;
  - ``an album or section not in the feed is ignored`` (parametryzowany: `openAlbum(id: "nope")`, `seeAll(section: "nope")` → zero `open`, zero zdarzeń);
  - ``see all opens the section's grid from home`` (`.sectionGrid(section, source: .home)`);
  - ``the node lists every action and the state`` (`ls` przez `IntrospectionSession`: `Home`, `actions OpenAlbum {id}, SeeAll {section}, Refresh, Retry`).
- [ ] **Krok 2:** `./test Presentation/Home`. Oczekiwane: FAIL (brak `HomeViewModel`).
- [ ] **Krok 3:** `HomeViewModel` i węzeł według przykładów 2–3 specu, z różnicami:
  - start w `.idle`, ładowanie przy pierwszym `focused()`;
  - `open` wołane z efektu, nie z `update`;
  - wiadomości: `.viewAction`, `.focused`, `.loaded([HomeSection])`, `.loadFailed`.
- [ ] **Krok 4:** `./test Presentation/Home`. Oczekiwane: PASS, 100% linii w `Sources/Home`.
- [ ] **Krok 5:** Testy AppRoot:
  - ``home loads once the tabs come into view``: `Harness` z feedem; przed `cameIntoView()` zero pobrań, po nim `phase == .ready`;
  - ``home behind the no-access screen does not load until access returns``;
  - ``opening a destination pushes its route and logs its screen view`` (parametryzowany po celach legacy);
  - ``ls shows Home with its own actions``.
  
  Istniejące testy z `LegacyScreen(.home)` przechodzą na `Screens`. Oczekiwane: FAIL, potem PASS po zmianach w AppRoot.
- [ ] **Krok 6:** `HomeView(viewModel:)` w `HomeUI` według przykładu 4 specu. Gałęzie loading/empty/failed bez zmian wyglądu; `.idle` rysuje się jak `.loading`. `StackView` mapuje `Route.home`.
- [ ] **Krok 7:** `behavior/home.test.mjs`:
  - `a signed-in user sees the feed and opens an album from it`: `Home` z `phase: "ready"`, `OpenAlbum {id: "1440935467"}` → `AlbumDetails`;
  - `an empty backend shows the empty state, not a failure` (`db.noSections`): `phase: "empty"`;
  - `a backend that fails shows the failure and retry tries again` (`db.sectionsFail`): `phase: "failed"`, `Retry` → nadal `failed`.
  
  `./test`. Oczekiwane: PASS, 14 starych podróży bez zmian.
- [ ] **Krok 8:** `BuildProject` obu schematów. Smoke na symulatorze:
  - start → feed;
  - pull-to-refresh (wskaźnik znika po przeładowaniu);
  - album → wstecz;
  - „See all” → album.
- [ ] **Krok 9:** Commit `Turn Home into a view model`.

### Task 4.2: `SectionGridViewModel`

**Pliki:**
- Utwórz w `Presentation/AppRoot/Sources/AppRoot/` (decyzja 2A): `SectionGridViewModel.swift`, `SectionGridViewModel+Introspection.swift`.
- `Route.swift`: `.sectionGrid(SectionGridViewModel)`; `screenView` z `section` i `source` jak dziś.
- `Screens.swift`: `.sectionGrid` daje nową trasę.
- `StackNavigator.swift`: usuń `openAlbumFromGrid` (analityka przechodzi do ViewModelu). `LegacyScreen.Kind` traci `.sectionGrid`.
- `AppRootUI/StackView.swift`: `SectionAlbumsGridView(name:albums:)` z tytułem z `state.title` i `onSelect` → `.openAlbum(id:)`.
- `Core/Analytics`: `AnalyticsScreen: Encodable`, jeśli jeszcze nie jest.
- Test: `Presentation/AppRoot/Tests/AppRootTests/SectionGridViewModelTests.swift`.
- `behavior/home.test.mjs`: podróż siatki.

**Interfejsy:**
- Konsumuje: `Destination`, `Screens.route(_:open:)` (4.1).
- Produkuje:
  - `public final class SectionGridViewModel: ViewModel`;
  - `init(title: Title, analyticsName: String, albums: [AlbumModel], source: AnalyticsScreen, analytics:, open:)`;
  - `State { title: Title; analyticsName: String; albums: [AlbumModel]; source: AnalyticsScreen }`;
  - `enum Title: Encodable, Equatable { case named(String) }` (4.4 dopisze `.artist`);
  - `Action { openAlbum(id: String) }`.
  - Węzeł `SectionGrid`, akcja `OpenAlbum {id}`.

- [ ] **Krok 1:** Testy:
  - ``an album tapped in the grid logs the grid as its source and opens it`` (`albumTap(source: .sectionGrid, section: analyticsName)`, `open(.album)`);
  - ``an album not in the grid is ignored``;
  - ``the grid's screen view keeps its section and source``.
  
  Oczekiwane: FAIL.
- [ ] **Krok 2:** Implementacja; testy StackNavigatora z `openAlbumFromGrid` przechodzą na ViewModel. Oczekiwane: PASS, 100% w `Sources/AppRoot`.
- [ ] **Krok 3:** Podróż `see all opens the section's grid and an album from it`: `SeeAll {section: "New Releases"}` → `SectionGrid` → `OpenAlbum` → `AlbumDetails`. `./test`: PASS.
- [ ] **Krok 4:** `BuildProject` obu schematów. Smoke:
  - Home → „See all” → album;
  - Account (zalogowany) → sekcja → album;
  - artysta → sekcja → album (ekran artysty jest jeszcze legacy i otwiera siatkę przez `Destination`).
- [ ] **Krok 5:** Commit `Give the section grid its own view model`. Plan testów Development przez MCP `RunAllTests`. Przegląd gałęzi, poprawki, PR 1.

---

## PR 2 · Album i artysta

### Task 4.3: `AlbumDetailsViewModel` (z kontenerem, M3)

**Pliki:**
- `Presentation/AlbumDetails/Package.swift`:
  - `.macOS(.v27)`;
  - `AlbumDetails`: `Analytics`, `CoreApp`, `IntrospectionKit`, `Models`, `HomeUseCases`;
  - `AlbumDetailsUI`: `AlbumDetails` + `CoreUI` (iOS);
  - bez `Composition`, `SwiftDataManager` i `ArtistDetails`.
- Logika (`Sources/AlbumDetails/`):
  - `ViewModel.swift`;
  - `AlbumDetailsViewModel.swift`;
  - `AlbumDetailsViewModel+Introspection.swift`;
  - `StarRatingScale.swift` i `TracklistLayout.swift` zostają w logice (tylko Foundation), razem ze swoimi testami.
- `Sources/AlbumDetailsUI/`: wszystkie widoki i katalog tekstów. `RateAlbumView` dostaje `rating: Double` i `onRate: (Double) -> Void`, a podgląd przeciągania trzyma w `@State` (decyzja 14).
- Usuń:
  - `AlbumDetailsDataModel.swift`, `AlbumDetailsContainer.swift`, `AlbumDetailsContainerDataModel.swift`;
  - ich testy;
  - zawartość `AlbumDetailsTestDoubles.swift`, poza tym, czego używają nowe testy.
- AppRoot:
  - `Route.album(AlbumDetailsViewModel)` (`screenView` z `album_id`);
  - `Screens`: `.album` i `.albumById`;
  - `TabNavigator.sessionChanged`: komunikat do albumów na wszystkich stosach;
  - `StackNavigator`: `var routes: [Route]` (korzeń + ścieżka);
  - `LegacyScreen.Kind` bez `.album` i `.albumById`.
- `./test` i `GUARDED`: `Presentation/AlbumDetails`.
- Fixtury:
  - `db.slow.json`: `{"dbDelayMs": 800}`;
  - `db.ratingFails.json`: `{"dbFailures": {"writes": ["album_ratings/1440935467/u1"]}}`.
- Utwórz: `behavior/album.test.mjs`. W `behavior/tabs.test.mjs` album `"1"` przechodzi na `"1440935467"`: album ładuje się teraz w Core, więc id bez fixtury to naruszenie sieci.

**Interfejsy:**
- Konsumuje: `Destination`, `Screens.route(_:open:)` (4.1).
- Produkuje:
  - `public final class AlbumDetailsViewModel: ViewModel`;
  - `init(source: Source, details: GetAlbumDetailsUseCaseProtocol, albumById: GetAlbumByIdUseCaseProtocol, session: SessionManager, players: MusicPlayerManager, analytics: AnalyticsManager, open:)`;
  - `enum Source { case album(AlbumModel), albumId(String) }`;
  - `State`:
    - `albumId: String`, `album: AlbumModel?`;
    - `phase: Phase (.loading, .ready, .failed)`;
    - `myRating: Double`, `savedRating: Double`, `hasLoadedRating: Bool`;
    - `isLoggedIn: Bool`, `player: MusicPlayer?`, `playUrl: URL?`.
  - `Action { rate(Double), openArtist, toggleTracklist(expanded: Bool), play, retry }`;
  - `func sessionChanged(isLoggedIn: Bool, player: MusicPlayer?)`.
  - Węzeł `AlbumDetails`, akcje `Rate {rating}`, `OpenArtist`, `ToggleTracklist {expanded}`, `Play`, `Retry`.

**Reguły `update`:** przykład 5 specu, plus:
- źródło `.albumId` ładuje album, a dopiero potem ocenę, utwory i link;
- `rate` tylko dla wartości z `StarRatingScale`, czyli 0…10;
- każdy zapis dostaje numer, a `.saved` i `.saveFailed` niosą swój numer:
  - `.saveFailed` cofa gwiazdki tylko wtedy, gdy to najnowszy zapis;
  - `.saved` ustawia `savedRating` zawsze, a `myRating` tylko dla najnowszego zapisu;
- gość: `rate` loguje `rateLoginRequiredTap` i z efektu woła `session.requestLogin(reason: .rating)`;
- po `sessionChanged(isLoggedIn: true)` ocena wczytuje się od nowa (decyzja 3A), a link odtwarzania liczony jest od nowa;
- `play` loguje `openInPlayerTap`; URL otwiera widok (`openURL`, decyzja 14).

- [ ] **Krok 1:** Testy w `AlbumDetailsViewModelTests`:
  - ``an album opened by id loads before its rating`` / ``a failed album load shows the failure and retry loads again``;
  - ``a stored rating shows on the stars once loaded``;
  - ``rating before the stored rating loads is ignored``;
  - ``the same rating again does not save`` (parity 8);
  - ``zero removes the rating`` (parity 8): `saveAlbumRating(rating: 0)`, `savedRating == 0`;
  - ``a failed save puts the stars back`` (parity 8);
  - ``an older failed save does not roll back a newer rating`` (Review Focus 1);
  - ``a saved rating shows the album's new average``: `getUpdatedAlbum` → `state.album.avgRating`;
  - ``ratings outside the scale are ignored`` (parametryzowany: 11, -1, 0.3);
  - ``a guest tapping the stars is asked to sign in for rating`` (parity 10): `requestLogin` z `.rating`, zero zapisów;
  - ``signing in on the album shows the play button and loads the rating`` (parity 10, decyzja 3A);
  - ``play links follow the player and need an account`` (parametryzowany: Spotify → `SpotifyLink.search`, Apple Music → `appleMusicUrl`, gość → `nil`);
  - ``missing tracks are fetched once`` / ``an album with tracks is not fetched again``;
  - ``opening the artist logs the tap and opens the artist of this album``;
  - ``toggling the tracklist and play are logged``;
  - ``the node lists every action``.
  
  Oczekiwane: FAIL.
- [ ] **Krok 2:** `AlbumDetailsViewModel` i węzeł. Oczekiwane: PASS, 100% w `Sources/AlbumDetails`.
- [ ] **Krok 3:** Testy AppRoot:
  - ``signing out reaches the albums on every stack`` (Review Focus 3): album na stosie home, zakładka account wybrana; po wylogowaniu `isLoggedIn == false`, `playUrl == nil`;
  - ``an album opened by id and by model both log its screen view``.
  
  FAIL, potem PASS.
- [ ] **Krok 4:** Widoki w `AlbumDetailsUI`:
  - `AlbumDetailsView(viewModel:)` z gałęziami loading/failed z dawnego kontenera;
  - bez overlaya gościa, `Task.detached` i `.task` poza `ArtworkColors`;
  - `StackView` mapuje `Route.album`.
- [ ] **Krok 5:** `behavior/album.test.mjs` (`device.signedIn`, `consent.given`, `catalog.discovery`):
  - `rating an album saves it and shows the new average` (parity 8): `Rate {rating: 10}` → `savedRating: 10`, `album.firebaseAlbumData.avgRating` = 9;
  - `zero removes my rating` (parity 8);
  - `a failed save puts the stars back` (`db.ratingFails`): `myRating == savedRating == 0`;
  - `a rating saved while leaving the album is there when it opens again` (parity 9, `db.slow`): `Rate {rating: 6}`, od razu `goBack`, `OpenAlbum` → `myRating: 6`;
  - `a guest rating is asked to sign in` (`device.guest`, parity 10): `Rate` → `LoginPrompt` z `reason: "rating"`.
  
  `./test`: PASS.
- [ ] **Krok 6:** `BuildProject` obu schematów, plan testów przez MCP `RunAllTests`. Smoke:
  - ocena przeciąganiem i tapnięciem, z błyskiem „Zapisano”;
  - zero usuwa ocenę;
  - Search → album po id;
  - gość → prompt, zalogowanie → przycisk odtwarzania i własna ocena.
- [ ] **Krok 7:** Commit `Turn album details into a view model`.

### Task 4.4: `ArtistDetailsViewModel`

**Pliki:**
- `Presentation/ArtistDetails/Package.swift`:
  - `.macOS(.v27)`;
  - `ArtistDetails`: `Analytics`, `IntrospectionKit`, `Models`, `ArtistUseCase`;
  - `ArtistDetailsUI`: `ArtistDetails` + `CoreUI` (iOS);
  - bez `Composition`.
- Logika:
  - `ViewModel.swift`, `ArtistDetailsViewModel.swift`, `ArtistDetailsViewModel+Introspection.swift`;
  - `ArtistSection.swift`: `Kind` (`latestRelease`, `albums`, `singles`) z `analyticsName` = „Latest Release”, „Albums”, „Singles & EPs”.
- `Sources/ArtistDetailsUI/`:
  - widoki i katalog tekstów;
  - `extension ArtistSection.Kind { public var title: LocalizedStringResource }`.
- Usuń: `ArtistDetailsDataModel.swift` i jego testy.
- AppRoot:
  - `Route.artist(ArtistDetailsViewModel)` (`screenView(.artistDetails)`);
  - `Destination.artistSection(ArtistSection)`;
  - `SectionGridViewModel.Title.artist(ArtistSection.Kind)`;
  - `Screens` dla `.artist`, `.artistOfAlbum` i `.artistSection`;
  - `StackView` rysuje tytuł `.artist(kind)` przez `kind.title`;
  - `LegacyScreen.Kind` bez artysty.
- CLI fixtury:
  - `music.artists.<artistId>` (`AppleMusicArtistData`) i `music.albumArtists.<albumId>` (id artysty) w `Fixtures.swift`, `Edges+Fixtures.swift` i `FakeMusicKitService`;
  - test w `BeatRateFixturesTests`;
  - tabela w skillu `reflex`;
  - artysta Daft Punk z „Discovery” w `catalog.discovery.json`.
- `./test` i `GUARDED`: `Presentation/ArtistDetails`.

**Interfejsy:**
- Konsumuje: `Destination`, `Screens`, `SectionGridViewModel.Title` (4.2).
- Produkuje:
  - `public final class ArtistDetailsViewModel: ViewModel`;
  - `init(source: Source, getArtist: GetArtistDetailsUseCaseProtocol, analytics:, open:)`;
  - `enum Source { case artistId(String), albumId(String) }`;
  - `State { phase: Phase (.loading, .ready, .failed); artist: AppleMusicArtistData?; sections: [ArtistSection] }`;
  - `public struct ArtistSection: Encodable, Equatable { kind: Kind; albums: [AlbumModel] }`;
  - `Action { openAlbum(id: String), seeAll(ArtistSection.Kind), retry }`.
  - Węzeł `ArtistDetails`, akcje `OpenAlbum {id}`, `SeeAll {section}` (`rawValue` rodzaju) i `Retry`.

- [ ] **Krok 1:** Testy:
  - ``an artist loads by id or through an album`` (parametryzowany);
  - ``sections come in order and empty ones are left out`` (z dzisiejszych testów `makeSections`);
  - ``a failed load shows the failure and retry logs and loads again``;
  - ``an album tapped on the artist logs its section and opens it``;
  - ``see all opens the section's grid with the artist's title``;
  - ``unknown albums and sections are ignored``;
  - ``the node lists every action``.
  
  FAIL, potem PASS, 100% w `Sources/ArtistDetails`.
- [ ] **Krok 2:** Fixtury artysty: testy `BeatRateFixturesTests` FAIL, potem PASS.
- [ ] **Krok 3:** Widoki w `ArtistDetailsUI`, mapowanie w `StackView`.
- [ ] **Krok 4:** Podróż `an album opens its artist and an album from the artist` (`album.test.mjs`): `OpenArtist` → `ArtistDetails` z `phase: "ready"` → `OpenAlbum` → `AlbumDetails` → `goBack` ×2. Istniejąca podróż artysty w `tabs.test.mjs` przechodzi bez zmian. `./test`: PASS.
- [ ] **Krok 5:** `BuildProject` obu schematów. Smoke:
  - album → artysta → sekcja → album;
  - Search → artysta;
  - artysta → wstecz.
- [ ] **Krok 6:** Commit `Turn artist details into a view model`.

### Task 4.5: Sprzątanie, dokumentacja, G4

**Pliki:**
- `LegacyScreen.Kind`: zostają tylko `search`, `account` i `accountGuest`. `LegacyNode` traci martwe gałęzie.
- Zależności pakietów, z odroczonych minorów fazy 3:
  - `Search` bez `AlbumDetails` i `ArtistDetails`, jeśli nieużywane;
  - `Account` bez `AlbumDetails`;
  - `AppRootUI` z `…UI` zamiast logiki tam, gdzie importuje widoki.
- `.claude/skills/reflex/SKILL.md`, „The tree today”:
  - węzły `Home`, `SectionGrid`, `AlbumDetails` i `ArtistDetails` z akcjami;
  - przepis „ekran na stosie”: `Destination` → `Screens` → `Route` → `StackView`.
- `CLAUDE.md`: drzewo `Presentation/` (Home, AlbumDetails, ArtistDetails jako Reflex).
- Plan: „Wyniki fazy 4” z tabelą G4.

| Kryterium | Próg |
| --- | --- |
| Parity 7–10 | każdy punkt ma zielony test (nazwa w tabeli) |
| Koszt ekranu (druga kalibracja) | czas z wpisów START i linie przed/po dla 4 ekranów, porównanie z G2 (ok. 16 min na ekran) i nowa ekstrapolacja na fazę 5 |
| Wyścig nawigacji na żywo | `navigation-race.mjs 120`: 0/120 |
| Scenariusz QA na żywo | `do OpenAlbum`, `do Rate {"rating":8}`, `do goBack`, `do selectTab {"tab":"account"}` przez `nc`; ocena przeciąganiem, pull-to-refresh, swipe-back palcem |
| Testy | `./test` zielony; plan testów Development zielony; liczba `@Test` nie mniejsza niż przed fazą |

- [ ] **Krok 1:** `grep -rn "DataModel" Presentation/{Home,AlbumDetails,ArtistDetails}`. Oczekiwane: pusto.
- [ ] **Krok 2:** Sprzątanie zależności i `LegacyScreen`. `BuildProject` obu schematów, `./test`, plan testów przez MCP.
- [ ] **Krok 3:** Debug na symulatorze: `node behavior/live/navigation-race.mjs 120` i scenariusz QA na żywo.
- [ ] **Krok 4:** Dokumentacja, tabela G4, koszt ekranu w ledgerze i w planie.
- [ ] **Krok 5:** Commit `Record G4 for the main journey`. Przegląd gałęzi, poprawki, PR 2. QA zalogowanego na iPhonie (ocena, usunięcie oceny, album → artysta → album) przed PR-em fazy.

---

## Pytania (decyzje fazy 4)

1. **Kiedy ładuje się Home?** `TabNavigator` powstaje przy starcie aplikacji, przed splashem, więc ViewModel Home ładujący się w `init` pobierałby feed równolegle ze splashem, zanim ten zapisze cache.
   - A: `AppNavigator` buduje `TabNavigator` dopiero przy pierwszym wejściu w zakładki. Home ładuje się w `init`, jak każdy ekran.
   - B: Home ładuje się przy pierwszym fokusie, o którym decyduje `TabNavigator` (jak decyzja 11 dla Search i Account). Ten sam mechanizm przyda się w fazie 5.
   - C: ładowanie w `init` przy starcie, z podwójnym pobraniem.
   - **Rekomendacja: B.** Zgodne z decyzją 11 i z punktem 4 fazy 3 w specu („komunikat `.focused` do ekranu na wierzchu”). Home za ekranem braku dostępu nie pobiera niczego, jak dziś.
2. **Gdzie żyje `SectionGridViewModel`?** Siatka nie ma dziś DataModelu ani pakietu; otwierają ją Home, Account i artysta.
   - A: w AppRoot, obok stosu, który ją rysuje.
   - B: nowy pakiet `SectionGrid` (tworzysz go w Xcode).
   - C: w pakiecie Home.
   - **Rekomendacja: A.** Jeden mały ViewModel bez własnych zależności. Nowy pakiet to Package.swift i target testów dla 40 linii.
3. **Ocena po zalogowaniu z promptu na ekranie albumu.** Dziś po zalogowaniu pojawia się przycisk odtwarzania, ale gwiazdki zostają na 0, nawet gdy użytkownik ocenił ten album wcześniej. Tapnięcie tej samej wartości zapisuje ją wtedy jeszcze raz.
   - A: po `sessionChanged(isLoggedIn: true)` ocena wczytuje się od nowa. To mała zmiana zachowania, nazwana w G4.
   - B: parity 1:1, bez wczytania.
   - **Rekomendacja: A.** Jedna wiadomość w `update` i test. Ekran pokazuje prawdę o koncie, na które użytkownik właśnie się zalogował.
4. **Wykonanie?**
   - A: natywnie, jak fazy 2–3, z przeglądem przed każdym PR-em.
   - B: subagent na zadanie.
   - **Rekomendacja: A.** Zadania dzielą `Destination` i `Screens`, więc kontekst jednej sesji się opłaca. Przegląd przed PR-em łapie resztę.

## Wyniki fazy 4

PR 1 (#59) i PR 2, 30.11–2.12.2026, symulator iPhone 17 Pro z iOS 27.2.

| Kryterium | Wynik |
| --- | --- |
| Parity 7 | `a failed refresh keeps the feed on screen` (HomeViewModelTests) |
| Parity 8 | `the same rating again does not save`, `zero removes the rating`, `a failed save puts the stars back`, `an older failed save does not roll back a newer rating` (AlbumDetailsViewModelTests); podróże `rating an album saves it and shows the new average`, `zero removes my rating`, `a failed save puts the stars back` |
| Parity 9 | podróż `a rating saved while leaving the album is there when it opens again` (zapis 800 ms, `goBack`, ponowne otwarcie) |
| Parity 10 | `a guest tapping the stars is asked to sign in for rating`, `signing in on the album shows the play button and loads the rating`; podróż `a guest rating is asked to sign in` |
| Koszt ekranu (druga kalibracja) | 4 ekrany w ok. 65 min pracy agenta: Home 11 min, siatka 6 min, poprawka po przeglądzie 16 min, album z kontenerem 14 min, artysta 18 min; czas zegarowy z wpisów START, razem z buildami i smoke. Średnio ok. 16 min na ekran, jak w G2. Linie (Sources, z widokami): Home 215 → 268, AlbumDetails 1112 → 1120, ArtistDetails 250 → 328; testy 709 → 1015. Ekstrapolacja na fazę 5 (Search, LoginPrompt, wybór odtwarzacza, AccountGuest, Account z Favorites/EditProfile/Share, Settings): ok. 2,5 h pracy agenta plus QA użytkownika |
| Wyścig nawigacji na żywo | `0/120 journeys lost a screen` (38 s; w fazie 3 12 s, bo album ładuje się w Core, a Home przeładowuje się po powrocie) |
| Scenariusz QA na żywo (`nc`) | `OpenAlbum` → AlbumDetails, `Rate {"rating":8}` jako gość → LoginPrompt `rating`, `dismiss`, `goBack` → Home, `selectTab account` → LoginPrompt `account`. Palcem: pull-to-refresh, tap gwiazdek gościa (prompt, bez błysku), „See all” → album, album → artysta → sekcja → album |
| Testy | `./test` zielony: podróże 24/24; Home 13, AlbumDetails 35, ArtistDetails 10, AppRoot 72, CLI 28; plan testów Development 829/829 (przed fazą 805 + 3 bez wyniku) |
| Zalogowany na iPhonie (2.12.2026) | ocena przeciąganiem i tapnięciem z błyskiem „Zapisano”, zero usuwa ocenę, nowa średnia, wylogowanie przy otwartym albumie, siatka z Account — wszystko przeszło |

Zmiany zachowania nazwane w fazie:
- Home ładuje się przy pierwszym fokusie, nie przy starcie (decyzja 1B); kolejne fokusy przeładowują cicho, jak dawne `.task`.
- Po zalogowaniu z promptu na ekranie albumu ocena wczytuje się od nowa (decyzja 3A).
- Zapisy oceny idą po kolei; cofa się tylko najnowszy nieudany (Review Focus 1).
