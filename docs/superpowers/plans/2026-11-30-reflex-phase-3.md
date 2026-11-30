# BeatRate → Reflex, faza 3: nawigacja w Core

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Cel:** Cała aplikacja jest nawigowalna z `./cli` i `nc`, zanim ekrany przejdą na ViewModele (faza 4).
- Zakładki, stosy, arkusze i alerty to stan nawigatorów w Core.
- `screen_view` pochodzi z nawigacji (decyzja 10).
- Strażnik 0,5 s ze `StackView` z repo trzyma szybkie podróże bez zgubionych ekranów.

**Architektura:**
- `TabNavigator` trzyma trzy `StackNavigator`-y: home, search i account.
- Na stosach leżą trasy legacy: obiekty z rodzajem ekranu i jego danymi. Dzisiejsze widoki zostają, ale nie nawigują same: zamiast `navigationDestination` i `NavigationLink` dostają zamknięcia, a ich `AnyView` znika.
- Arkusze i alerty to pola stanu nawigatorów. Treść arkusza dalej daje stary widok, ale to, czy arkusz jest pokazany, decyduje Core.
- W fazie 4 trasy legacy zamieniają się kolejno w trasy z ViewModelami.

**Stos:** jak w fazie 2. Swift 6.4.2, Xcode 27.2, SwiftPM, Swift Testing, Observation, Node 22.

**Spec:** `docs/superpowers/specs/2026-11-24-reflex-migration-design.md`, sekcje:
- „Faza 3”;
- przykład 6 („Nawigacja w Core”);
- lista parity, punkty 2, 11, 15 i 22;
- decyzje 10, 11 i 14 oraz M8 i M9.

**Referencja:** `ReflexArchitecture_iOS` @ `befa64a`, pliki:
- `Core/Sources/InventoryCore/StackNavigator.swift`;
- `Core/Sources/InventoryCore/StackNavigator+Introspection.swift`;
- `Core/Sources/InventoryCore/TabNavigator*.swift`;
- `Mobile/StackView.swift`, `Mobile/RootView.swift`;
- `behavior/live/navigation-race.mjs`, `behavior/tabs.test.mjs`.

## Global Constraints

- Gałęzie zadań wycinamy z `feature/reflex-phase-3`, a ta powstaje z `feature/reflex` po merge'u #54. PR-y idą do `feature/reflex-phase-3` (memory: reflex-branching). Zanim wytniesz gałąź, sprawdź, czy PR jest zmergowany: `gh pr view <N> --json mergedAt`.
- Nowe pakiety tworzy użytkownik. W tej fazie nie ma nowych pakietów, tylko targety w istniejących.
- Wszystko z fazy 2 nadal obowiązuje:
  - `.defaultIsolation(MainActor.self)`, bez flag upcoming;
  - `…UI` w `#if os(iOS)`;
  - wewnętrzna kopia protokołu `ViewModel`;
  - `update` nie woła rodzica ani niczego, co czyta jego stan;
  - stan trzyma znaczenia, nie teksty.
- Logika nawigacji (`AppRoot`) buduje się na macOS. Widoki (`AppRootUI`) importują stare pakiety ekranów tylko z `.when(platforms: [.iOS])`.
- Zero zmian zachowania poza nazwanym wyjątkiem decyzji 10: `screen_view` liczone z fokusu nawigacji. Nazwy zdarzeń i parametry zostają: `album_id`, `section`, `source`, `mode`.
- Testy: Swift Testing, `Stub…`/`Fake…`, bez globali. Jedynym testem, który dotyka `Graph.current`, zostaje test korzenia.
- Po każdym zadaniu:
  - Xcode MCP `BuildProject` dla aktywnego schematu, a drugi schemat z CLI;
  - `./test` z dotkniętymi pakietami, a strażnik i podróże i tak idą zawsze;
  - pokrycie 100% linii w `Sources/AppRoot`.

## Review Focus

1. **Wyścig ścieżki `NavigationStack`:** SwiftUI odpisuje ścieżkę po animacji. Bez strażnika 0,5 s szybkie `do` przez `nc` gubią ekrany. Pilnuje tego `navigation-race.mjs` (3.4): 0/120 zgubionych.
2. **`NavigationLink(value:)` w ekranach legacy:** każdy taki link dopisuje do ścieżki wartość, która nie jest `Route`, i psuje stos (memory: nav-destination-ispresented-gotcha). Dziś mają je `ArtistSectionView` i `ArtistAlbumsGridView`. Pilnuje tego krok grep w 3.3 (zero `NavigationLink` i `navigationDestination` w `Presentation/*/Sources`) i smoke: artysta → album → wstecz → artysta.
3. **Liczby `screen_view`:** zdarzenie z fokusu nie może dublować się z tym z `.onAppear`. Każde przeniesione `screen_view` jest usunięte z widoku. Pilnuje tego scenariusz kontrolny w 3.4, porównany z buildem sprzed fazy.
4. **Zakładka Account gość/zalogowany:** po zalogowaniu albo wylogowaniu korzeń stosu account zmienia się, a ścieżka się czyści. Stary ekran nie może zostać pod nowym. Pilnuje tego test ``logging in swaps the account root and clears its path`` (3.1).
5. **Treść arkusza a jego stan:** arkusz pokazywany przez Core (`.sheet(item:)`) musi trzymać treść podczas zamykania, a zamknięcie gestem musi dojść do Core jako `dismiss`. Inaczej po zamknięciu `ls` pokazuje arkusz, którego nie ma. Pilnuje tego test ``dismissing a sheet returns focus to the screen under it`` (3.5) i smoke ze swipe-down.

## Decyzje fazy 3 (zatwierdzone 2026-11-30, wszystkie rekomendacje)

1A: `Route.legacy(LegacyScreen)`. 2A: liście legacy dostają tylko pushe z samego id. 3B: Core decyduje o pokazaniu wszystkich arkuszy, treść daje stary widok. 4A: bez `screen_view` przy powrocie z tła. 5A: użytkownik usuwa pakiet `TabBar` w 3.3. 6A: wykonanie natywne, przegląd przed każdym PR-em. Szczegóły na końcu, w „Pytaniach”.

## Gałęzie i PR-y

| PR | Gałąź (od `feature/reflex-phase-3`) | Zadania |
| --- | --- | --- |
| PR 1 | `task/reflex-tabs-stacks` | 3.1–3.4 |
| PR 2 | `task/reflex-sheets-alerts` | 3.5–3.6 |
| PR fazy | `feature/reflex-phase-3` → `feature/reflex` | po G3 |

---

## PR 1 · Zakładki i stosy

### Task 3.1: `Route`, `StackNavigator`, `TabNavigator` w Core

**Pliki:**
- Utwórz w `Presentation/AppRoot/Sources/AppRoot/`:
  - `Route.swift`
  - `StackNavigator.swift` (kopia z repo + `focus` i `open`)
  - `StackNavigator+Introspection.swift`
  - `TabNavigator.swift`
  - `TabNavigator+Introspection.swift`
- Zmień:
  - `AppNavigator.swift`: w fazie `.tabs` trzyma `tabs: TabNavigator!`, a `selectedTab(String)` znika.
  - `AppNavigator+Introspection.swift`: dziecko w fazie `.tabs` to `tabs.introspectionNode`.
- Zmień: `Domain/AppUseCases` (`GetAppUseCaseProtocol.hasMusicAccess() async -> Bool`) i `Data/Repositories/MusicRepository` (`isMusicKitAuthorized() async -> Bool` nad `MusicKitServiceProtocol.isAuthorized()`). Do tego `Graph` (`GetAppUseCase(swiftDataManager:musicRepository:)`) i testy obu pakietów.
- Testy: `Presentation/AppRoot/Tests/AppRootTests/StackNavigatorTests.swift`, `TabNavigatorTests.swift`, zmiany w `AppNavigatorTests.swift`.

**Interfejsy:**

```swift
/// A screen still built the old way, with what it shows. Compared by identity, so the same
/// album pushed twice is two screens, as SwiftUI needs for a path element.
public final class LegacyScreen: Hashable {
    public enum Kind: Equatable {
        case home, search, account, accountGuest
        case sectionGrid(HomeSection, source: AnalyticsScreen)
        case album(AlbumModel)
        case albumById(String)
        case artist(id: String)
        case artistOfAlbum(albumId: String)
    }
    public let kind: Kind
    public init(_ kind: Kind)
}
nonisolated public enum Route: Hashable { case legacy(LegacyScreen) }   // phase 4 adds view-model cases

@Observable public final class StackNavigator: ViewModel {
    public struct State { public var root: Route; public var path: [Route] }
    public enum Action { case goBack, popTo(depth: Int) }
    enum Message { case viewAction(Action), push(Route), replaceRoot(Route), focused }
    public func send(action: Action)
    func push(_ route: Route)
    func replaceRoot(_ route: Route)          // account: guest ↔ signed in; clears the path
    var top: Route { get }
    init(root: Route, onFocus: @escaping (Route) -> Void)   // onFocus runs from an effect, never inside update
}

nonisolated public enum MainTab: String, CaseIterable, Encodable, Sendable { case home, search, account }

@Observable public final class TabNavigator: ViewModel {
    public struct State: Encodable, Equatable { public var selected = MainTab.home; public var hasMusicAccess = true }
    public enum Action { case selectTab(MainTab), sceneBecameActive }
    enum Message { case viewAction(Action), musicAccessChecked(Bool), sessionChanged(isLoggedIn: Bool) }
    public let home: StackNavigator, search: StackNavigator, account: StackNavigator
    init(getApp: any GetAppUseCaseProtocol, session: SessionManager, analytics: AnalyticsManager, isLoggedIn: Bool)
}
```

Zachowanie (`update`):
- `selectTab(tab)` dla innej zakładki: `selected = tab`, log `.tabSelected(tab: tab.rawValue)` (dzisiejszy `String(describing:)` daje te same nazwy), a potem efekt `stack.focus()`.
- `selectTab(tab)` dla tej samej zakładki: `stack.popTo(depth: 0)`, czyli ponowny tap wraca do pierwszego ekranu (parity 22).
- `sceneBecameActive` i `init`: efekt `hasMusicAccess()` → `musicAccessChecked`.
- `sessionChanged`: korzeń stosu account to `.account` albo `.accountGuest`, a ścieżka jest czyszczona. Zmianę obserwujemy przez `Observations { session.isLoggedIn }`.
- Fokus zakładki account z korzeniem gościa woła `session.autoPromptForAccountIfNeeded()` (parity 11), z efektu.
- `StackNavigator`: `push` i `goBack`/`popTo` zmieniają wierzch, a potem efekt `onFocus(top)`. `popTo` poza zakresem i `goBack` na korzeniu nic nie robią (testy no-op).

Węzły:
- `TabBar` pożycza `selectTab {tab}`; nieznana zakładka jest odrzucana z listą zakładek, jak w repo.
- `Stack` pożycza `goBack`.
- Trasa legacy to węzeł z nazwą (`Home`, `Search`, `Account`, `AccountGuest`, `SectionGrid`, `AlbumDetails`, `ArtistDetails`) i ze stanem z danych trasy (`{"albumId":…}`, `{"section":…}`, `{"artistId":…}`). Pożycza tylko pushe, które Core umie zrobić z samego id (pytanie 2): `Home`, `Search` i `SectionGrid` mają `OpenAlbum {id}` (push `.albumById`), a `AlbumDetails` ma `OpenArtist` (push `.artistOfAlbum`).
- Przy `hasMusicAccess == false` zakładki home i search pokazują liść `MusicAccessUnavailable` z akcją `OpenSettings` (log `.openSystemSettingsTap`; samo otwarcie URL zostaje w widoku).

- [ ] **Krok 1: Testy, które padają:**

```swift
@Test func `selecting another tab switches to it, logs it and focuses its top screen`()
@Test func `tapping the selected tab again pops its stack to the first screen`()
@Test func `logging in swaps the account root and clears its path`()            // Review Focus 4
@Test func `a guest focusing the account tab is prompted once per session`()     // parity 11
@Test func `music access is read at start and again when the scene becomes active`()
@Test(arguments: [-1, 3]) func `popping to a depth that does not exist changes nothing`(depth: Int)
@Test func `going back on the first screen changes nothing`()
@Test func `the node shows the selected tab's top screen with its data and lends selectTab and goBack`()
@Test func `an unknown tab is refused with the list of tabs`()
@Test func `OpenAlbum pushes the album by id and OpenArtist pushes its artist`()
```

- [ ] **Krok 2:** `./test Presentation/AppRoot Domain/AppUseCases Data/Repositories/MusicRepository`. Oczekiwane: FAIL.
- [ ] **Krok 3:** Zaimplementuj. `onFocus` i `autoPrompt` wołaj z efektu (zasada z 2.4).
- [ ] **Krok 4:** Ten sam `./test`. Oczekiwane: zielone, a pokrycie `Sources/AppRoot` 100%.
- [ ] **Krok 5:** Commit `Hold tabs and stacks as Core state`.

### Task 3.2: `screen_view` z fokusu nawigacji

**Pliki:**
- Zmień: `TabNavigator.swift` (fokus → zdarzenie) i `Route.swift` (`var screenView: AnalyticsEvent`).
- Zmień, czyli usuń `.onAppear { …screenView… }`:
  - `HomeView.swift:104,117`
  - `SearchView.swift:104`
  - `AccountView.swift:117,126`
  - `AccountGuestView.swift:88`, a także `autoPromptIfNeeded` z `.onAppear` (teraz robi to Core)
  - `AlbumDetailsView.swift:98`
  - `ArtistDetailsView.swift:53,82`

Arkusze (`settings`, `editProfile`, `favoritesManager`, `favoritesShare`, `deleteAccount`, `loginPrompt`, `musicPlayerPicker`) przechodzą w 3.5.

Mapowanie tras na `screen_view`, z parametrami jak dziś:

| Trasa | Zdarzenie |
| --- | --- |
| `.home` / `.search` / `.account` / `.accountGuest` | `.screenView(.home / .search / .account / .accountGuest)` |
| `.sectionGrid(section, source)` | `.screenView(.sectionGrid, ["section": section.analyticsName, "source": source.rawValue])` |
| `.album(a)` / `.albumById(id)` | `.screenView(.albumDetails, ["album_id": id])` |
| `.artist`, `.artistOfAlbum` | `.screenView(.artistDetails)` |

Fokus to:
- wejście do zakładek (wierzch zakładki home);
- push;
- odsłonięcie przez `goBack` albo `popTo`;
- przełączenie zakładki;
- powrót do aplikacji (`sceneBecameActive`) **nie** jest fokusem, bo dziś `.onAppear` też nie odpala się przy powrocie z tła.

- [ ] **Krok 1: Testy, które padają** (`TabNavigatorTests`, zdarzenia z `StubAnalyticsBackend` z kolejnością):

```swift
@Test func `a control journey logs the same screen views as the views did`()
    // tabs: home → OpenAlbum → goBack → selectTab search → selectTab account (guest) → selectTab home (re-tap: pop)
    // expected names: home, album_details, home, search, account_guest, home
@Test(arguments: [/* each Route kind */]) func `each route logs its screen view with today's parameters`(…)
@Test func `switching back to a tab logs the screen on its top, not its root`()
```

- [ ] **Krok 2:** `./test Presentation/AppRoot`. Oczekiwane: FAIL.
- [ ] **Krok 3:** Zaimplementuj i usuń wywołania z widoków (grep `screenView(` w `Presentation/*/Sources` zostawia tylko arkusze i Splash).
- [ ] **Krok 4:** `./test Presentation/AppRoot` zielone; obie aplikacje się budują.
- [ ] **Krok 5:** Commit `Log screen views from navigation focus`.

### Task 3.3: Widoki: `StackView`, zakładki z Core, ekrany legacy bez nawigacji

**Pliki:**
- Utwórz w `Presentation/AppRoot/Sources/AppRootUI/`:
  - `StackView.swift`: kopia z repo, bez zmian strażnika (M8); `screen(_:)` mapuje `LegacyScreen.Kind` na stare widoki z zamknięciami.
  - `MusicAccessUnavailableView.swift`: przeniesiony z `TabBarView.swift`, razem ze stringami `musicAccess*` i `tab*`.
- Zmień: `RootView.swift`.
  - Faza `.tabs` to `TabView(selection: Binding(get: tabs.state.selected, set: { tabs.send(action: .selectTab($0)) }))` z trzema `StackView`.
  - `.onChange(of: scenePhase)` wysyła `.sceneBecameActive`.
  - `@State selection` i `.selectedTab` znikają.
- Zmień: `Presentation/AppRoot/Package.swift`. `AppRootUI` zależy (iOS) od Home, Search, Account, AlbumDetails, ArtistDetails i CoreUI zamiast od TabBar.
- Zmień ekrany legacy: zamknięcia zamiast nawigacji, bez `NavigationStack`, `navigationDestination`, `NavigationLink` i `AnyView`.
  - `Core/CoreUI/.../HomeSectionView.swift` i `SectionAlbumsGridView.swift`: `onSelect: (AlbumModel) -> Void` zamiast `Binding<AlbumModel?>` (M9).
  - `HomeView(onOpenAlbum:onOpenSection:)`: analityka tapnięć zostaje w widoku, jak dziś.
  - `SearchView(onOpenAlbum: (String) -> Void, onOpenArtist: (String) -> Void)`.
  - `AlbumDetailsView(album:onOpenArtist:)` i `AlbumDetailsContainer(albumId:onOpenArtist:)`.
  - `ArtistDetailsView(source:onOpenAlbum:onOpenSection:)`: `ArtistSectionView` i `ArtistAlbumsGridView` dostają przyciski z zamknięciem zamiast `NavigationLink(value:)` (Review Focus 2).
  - `AccountView(onOpenAlbum:onOpenSection:)`.
- Usuń: `HomeNavigationStack.swift`, `AccountNavigationStack.swift`, pakiet `TabBar` (USER: usuń z projektu w Xcode, pytanie 5) i jego linki w `project.pbxproj`.
- Tapnięcia w siatce sekcji renderowanej przez `StackView` logują `albumTap(source: .sectionGrid, …)` przez `StackNavigator.open(album:from:)`. To jedyna analityka tapnięć, która przechodzi do Core, bo siatki nie renderuje już żaden stary widok.

- [ ] **Krok 1:** Zrób zmiany i build obu schematów: zielony.
- [ ] **Krok 2:** `grep -rnE 'NavigationLink|navigationDestination|AnyView|NavigationStack' Presentation/*/Sources`. Oczekiwane: tylko `StackView`, Settings (jej stos przechodzi w 3.5), `FavoritesManagerView`, `EditProfileView` i podglądy `#Preview`.
- [ ] **Krok 3:** Plan testów Development na symulatorze: TEST SUCCEEDED.
- [ ] **Krok 4:** Smoke na symulatorze:
  - Home → album → artysta → album z listy artysty → wstecz ×3 (Review Focus 2);
  - Home → „See all” → album → wstecz;
  - Search → wynik albumu → wstecz, artysta → album;
  - Account zalogowany → sekcja → album;
  - ponowny tap Home na albumie wraca do Home;
  - odmowa MusicKit pokazuje ekran braku dostępu z przyciskiem do Ustawień.
- [ ] **Krok 5:** Commit `Show the tabs and stacks Core holds`.

### Task 3.4: Podróże, wyścig nawigacji i scenariusz kontrolny `screen_view`

**Pliki:**
- Utwórz: `behavior/tabs.test.mjs`, czyli podróże bez UI:
  - start gościa: fokus `Home` w `TabBar`;
  - `selectTab search` → `Search`, a `selectTab account` → `LoginPrompt` (auto-prompt raz), potem `dismiss` → `AccountGuest`; ponowny `selectTab account` nie pokazuje promptu;
  - `OpenAlbum {id}` → `AlbumDetails {albumId}` → `OpenArtist` → `ArtistDetails` → `goBack` ×2 → `Home`;
  - na `AlbumDetails` `selectTab home` (ponowny tap) → `Home`;
  - `music.refused` → `MusicAccessUnavailable` na home i search, a `Account` działa (parity 2);
  - przy `catalog.discovery` `ArtistDetails` potrzebuje fixtury artysty: dodaj `music.artists.<albumId>` do `FakeMusicKitService` i tabeli fixtur (jedna nowa sekcja, test w `BeatRateFixturesTests`).
- Utwórz: `behavior/live/navigation-race.mjs`, czyli kopię z repo z krokami:
  - `selectTab home`, `OpenAlbum {id pierwszego albumu}`, `OpenArtist`, `goBack`, `goBack`;
  - potem `selectTab search` i `selectTab home`;
  - wynik `N/120`.
- Ledger: scenariusz kontrolny `screen_view`.
  - Ta sama sekwencja palcem na symulatorze na buildzie sprzed fazy (`feature/reflex` @ merge #54) i po: Home, album, wstecz, Search, Account (gość), Home, a potem w drugiej zakładce `See all` i album.
  - Zdarzenia liczymy z `log show --predicate 'category == "analytics"'` („Logged event: screen_view …”, analityka włączona).
  - Różnice zapisz jako odstępstwa od decyzji 10.

- [ ] **Krok 1:** `./test`. Oczekiwane: nowe podróże FAIL, dopóki CLI nie ma fixtury artysty.
- [ ] **Krok 2:** Fixtura artysty i podróże. Oczekiwane: `./test` zielony.
- [ ] **Krok 3:** Debug na symulatorze, `node behavior/live/navigation-race.mjs 120`. Oczekiwane: `0/120 journeys lost their push` (G3).
- [ ] **Krok 4:** Scenariusz kontrolny przed i po; tabela w ledgerze i w „Wynikach fazy 3”.
- [ ] **Krok 5:** Commit `Walk the tabs headlessly and race them live`. Przegląd gałęzi, poprawki, PR 1.

---

## PR 2 · Arkusze i alerty

### Task 3.5: Arkusze i alerty jako stan nawigatorów

**Model:** Core decyduje, **czy** arkusz albo alert jest pokazany. Stary widok dalej daje **treść**: pokazuje `.sheet(item:)` albo `.alert` na bindingu do stanu nawigatora, a zamknięcie wysyła `dismiss` (pytanie 3).

**Pliki:**
- `TabNavigator.swift`: `State.sheets: [Sheet]` (wierzch = pokazany arkusz).
  - `enum Sheet: String, Encodable, Identifiable { case settings, editProfile, favoritesManager, favoritesShare }`;
  - akcje `present(Sheet)` (wysyłane przez stare widoki) i `dismissSheet`;
  - stos Settings: `settings: StackNavigator` z korzeniem `.settings` i pushem `.playerPicker` (nowe rodzaje `LegacyScreen.Kind`);
  - `editProfile` może otworzyć nad sobą `favoritesManager`, dlatego stos; `dismissSheet` zdejmuje wierzch.
- `State.alert: Alert?` z `enum Alert: String, Encodable { case logoutConfirm, clearRecents, deleteAccount }`. Akcje `confirmAlert` i `cancelAlert` wołają zamknięcie zarejestrowane przez stary widok przy `present` (pytanie 3, wariant B), z efektu. To zamknięcie jest drugim polem nawigatora poza `State` (obok uchwytów `Task`, M5): przejściowe, znika, gdy ekran przejdzie na ViewModel.
- Widoki: `AccountView` i `AccountGuestView` (ustawienia, edycja profilu, ulubione, karta do udostępnienia), `EditProfileView` (ulubione), `SettingsView` (wylogowanie, usuwanie konta, wybór odtwarzacza jako push na stosie Settings), `RecentAlbumsSection` (czyszczenie). Każdy `@State var showing…` i `isPresented:` zamieniamy na stan nawigatora.
- `screen_view` arkuszy z prezentacji w Core: `settings`, `editProfile`, `favoritesManager`, `favoritesShare`, `deleteAccount`, `musicPlayerPicker {mode: change}`. Usuń ich `.onAppear`. `loginPrompt` zostaje w `LoginPromptView` do fazy 5.
- Węzły:
  - arkusz to węzeł z nazwą (`Settings`, `EditProfile`, `FavoritesManager`, `FavoritesShare`) i pożycza `dismiss`;
  - stos Settings pożycza `goBack`;
  - alert to węzeł (`LogoutConfirm`, `ClearRecents`, `DeleteAccount`) z akcjami `Confirm` i `Cancel`.
- Kolejność dzieci w `App`: `LoginPrompt` > `AnalyticsConsent` > `TabBar`. W `TabBar` kolejność to alert > arkusz > stos zakładki.

- [ ] **Krok 1: Testy, które padają:**

```swift
@Test func `presenting a sheet shows it over the tab and logs its screen view`()
@Test func `dismissing a sheet returns focus to the screen under it`()        // Review Focus 5
@Test func `a sheet opened from a sheet closes back to the first one`()       // editProfile → favoritesManager
@Test func `confirming an alert runs the action the screen registered, cancelling does not`()
@Test func `settings pushes the player picker on its own stack`()
@Test func `a second present while a sheet is up is ignored`()
```

- [ ] **Krok 2–4:** Wykonaj RED → implementacja → GREEN dla `./test Presentation/AppRoot`, z pokryciem 100%. Potem build obu schematów i plan testów.
- [ ] **Krok 5:** Smoke:
  - Account → Settings → wybór odtwarzacza → wstecz → swipe-down Settings;
  - edycja profilu → ulubione → zamknij oba;
  - karta do udostępnienia, potem zamknij;
  - wylogowanie: alert → Cancel, potem alert → Logout;
  - czyszczenie ostatnich wyszukiwań.

  Przez `nc` to samo: `ls` pokazuje arkusz albo alert, a `do dismiss`, `do Confirm` i `do Cancel` zmieniają ekran.
- [ ] **Krok 6:** Commit `Hold sheets and alerts as navigator state`.

### Task 3.6: Dokumentacja, G3

- `CLAUDE.md` i skill `reflex`, sekcja „The tree today”, po nowemu:
  - `App` → `TabBar` → (`Alert` | `Sheet` | `Stack` → ekran);
  - akcje `selectTab`, `goBack`, `dismiss`;
  - przepis na ekran: trasa w `Route` i rodzaj w `StackView`.
- `Core/CoreUI/DesignSystem.md`: akapit „Widok w Reflex” (spec, „Zmiany w dokumentacji”, faza 3) z listą dozwolonego stanu lokalnego z decyzji 14.
- „Wyniki fazy 3” w tym planie, czyli tabela G3:

| Kryterium | Próg |
| --- | --- |
| `ls` pokazuje każdy ekran, arkusz i alert | trasy legacy jako węzły z nazwą |
| Wyścig nawigacji na żywo | 0/120 |
| `screen_view` w scenariuszu kontrolnym | zgodne z buildem sprzed fazy albo różnice nazwane |
| Podróże i testy Swift | zielone, bez regresji |

- [ ] Commit `Document navigation in Core and record G3`. Przegląd gałęzi, poprawki, PR 2, potem PR fazy.

---

## Pytania (decyzje fazy 3)

1. **Jak wyglądają trasy, zanim ekrany mają ViewModele?**
   - A: `Route.legacy(LegacyScreen)`, czyli obiekt z rodzajem ekranu i jego danymi, porównywany po tożsamości. W fazie 4 każdy rodzaj zamienia się w przypadek z ViewModelem.
   - B: od razu przypadki z pustymi ViewModelami-opakowaniami nad starymi DataModelami.
   - **Rekomendacja: A.** Zero kodu na wyrzucenie w fazie 4; B to 7 klas żyjących jedną fazę.
2. **Czy liście legacy dostają akcje?** Spec mówi, że legacy jest „bez akcji”, ale G3 wymaga wyścigu przez `nc`, a do tego potrzebny jest push.
   - A: tylko pushe, które Core robi z samego id: `OpenAlbum {id}` na Home, Search i SectionGrid oraz `OpenArtist` na AlbumDetails.
   - B: żadnych akcji; wyścig tylko na zakładkach i `goBack` po pushach palcem.
   - **Rekomendacja: A.** Dają prawdziwy wyścig pushy i podróże w głąb stosu. To odstępstwo od specu, ale wąskie: palec robi to samo.
3. **Kto daje treść arkusza, gdy pokazanie jest w Core?**
   - A: tylko arkusze bez danych ekranu (Settings z jej stosem, alerty); edycja profilu, ulubione i karta zostają w widoku do fazy 5.
   - B: wszystkie. Core decyduje, czy arkusz jest pokazany, a stary widok daje treść na bindingu; alerty wykonują zamknięcie zarejestrowane przez widok.
   - C: wszystkie arkusze przesuwamy do fazy 5, razem z Account i Settings.
   - **Rekomendacja: B.** Spełnia G3 („`ls` pokazuje każdy ekran”) bez przenoszenia danych Account do Core przed czasem.
4. **`screen_view` przy powrocie z tła?**
   - A: nie (jak dzisiejsze `.onAppear`).
   - B: tak, jako fokus.
   - **Rekomendacja: A.** Liczby zostają porównywalne.
5. **Pakiet `TabBar` po przeniesieniu zakładek do AppRoot?**
   - A: usuwasz go z projektu w Xcode w zadaniu 3.3 (krok USER).
   - B: zostaje pusty do fazy 6.
   - **Rekomendacja: A.**
6. **Wykonanie?**
   - A: natywnie, jak faza 2, z przeglądem przed każdym PR-em.
   - B: subagent na zadanie.
   - **Rekomendacja: A.**

## Wyniki fazy 3

PR 1 (zakładki i stosy), 30.11.2026, symulator iPhone 17 Pro z iOS 27.2 (urządzenia „iPhone Duo” nie da się założyć z tym runtime'em):

| Kryterium | Wynik |
| --- | --- |
| `ls` pokazuje każdy ekran | zakładki, stosy i trasy legacy jako węzły z nazwą i danymi; arkusze w PR 2 |
| Wyścig nawigacji na żywo | `0/120 journeys lost a screen` (`behavior/live/navigation-race.mjs`, 12 s) |
| `screen_view` w scenariuszu kontrolnym | identyczne przed i po: ten sam ciąg 13 zdarzeń (8 × `screen_view`) z tymi samymi parametrami. Scenariusz: zimny start, album, wstecz, Search, Account gościa z promptem, „Maybe later”, Home. Build sprzed fazy z `feature/reflex` @ c52f87d. |
| Podróże i testy Swift | 14/14 w Node; AppRoot 42/42; plan testów Development przechodzi |

PR 2 (arkusze i alerty), 30.11.2026, ten sam symulator:

| Kryterium | Wynik |
| --- | --- |
| `ls` pokazuje każdy ekran, arkusz i alert | tak: arkusz na wierzchu (`Settings`, …, `dismiss`) i alert (`LogoutConfirm`, `ClearRecents`: `Confirm`, `Cancel`) jako węzły nad stosem |
| Arkusze i alerty w obie strony | gość na żywo: Settings otwarte tapnięciem, zamknięte przeciągnięciem i przez `nc` (`dismiss`); „Clear” w Search: `Cancel` przez `nc` zostawia listę, „Clear” w UI ją czyści. Zalogowany na iPhonie (30.11.2026): wybór odtwarzacza i powrót, alert wylogowania (Cancel i Logout), arkusz usuwania konta, edycja profilu → ulubione, karta, ekran artysty — wszystko przeszło |
| `screen_view` | arkusze logują przy pokazaniu w Core zamiast w `onAppear`: te same nazwy ekranów; picker loguje sam (tryb `change`) |
| Podróże i testy Swift | 14/14 w Node; AppRoot 57/57 (100% linii); plan testów Development 805 zaliczonych, 3 bez wyniku (parametryzowane słowniki w FirebaseServiceTests, jak przed fazą) |

Znalezisko spoza fazy: na iOS 27.2 ekran artysty wywraca aplikację. MusicKit woła `fatalError` w `MusicCatalogResourceIncrementalLoader` przy `nextBatch()` na albumach artysty (`MusicKitService.allBatches`, kod bez zmian od fazy 1). Naprawione w #56 (do `development`), wciągnięte do tej gałęzi przez merge `development`.
