# BeatRate → Reflex, faza 5: pozostałe ekrany

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Cel:** Zero DataModeli. Search, prompt logowania, wybór odtwarzacza, Account (z ulubionymi, edycją profilu i kartą) oraz Settings (z wylogowaniem i usuwaniem konta) są ViewModelami Reflex, a każdy punkt listy parity ma test.

**Architektura:**
- Ekrany na stosach (Search, Account, AccountGuest) dostają trasy z ViewModelami jak w fazie 4: `Destination` → `Screens` → `Route` → `StackView`. `LegacyScreen` znika.
- Treść arkuszy (Settings, wybór odtwarzacza, usuwanie konta, edycja profilu, ulubione, karta) to ViewModele tworzone przez `TabNavigator` przy `present`. Wynik wraca do ekranu, który arkusz otworzył, przez zamknięcia (decyzja 2).
- Prompt logowania i wybór odtwarzacza w onboardingu tworzy `AppNavigator`.
- Alert potwierdza się w ViewModelu, który go podniósł: `TabNavigator` kieruje `Confirm` według rodzaju alertu, a rejestr zamknięć z fazy 3 znika (decyzja 3).
- Logika ekranów nie importuje SDK: `ASAuthorization`, `ASAuthorizationError` i `MusicKit.MusicAuthorization` zostają w widokach albo za use case'em, a ViewModel dostaje znaczenia.

**Stos:** jak w fazie 4. Swift 6.4.2, Xcode 27.2, SwiftPM, Swift Testing, Observation, Node 22.

**Spec:** `docs/superpowers/specs/2026-11-24-reflex-migration-design.md`, sekcje:
- „Faza 5”;
- lista parity, punkty 11–21;
- decyzje 11 (Search i Account ładują się przy pierwszym fokusie), 12, 13 i 14 oraz M4 i M5.

## Global Constraints

- Gałęzie zadań wycinamy z `feature/reflex-phase-5`, a ta powstaje z `feature/reflex` po merge'u #61. PR-y idą do `feature/reflex-phase-5`. Zanim wytniesz gałąź, sprawdź merge: `gh pr view 61 --json mergedAt`.
- Nowe pakiety tworzy użytkownik; w tej fazie dochodzą tylko targety `…UI` i `.macOS(.v27)` w istniejących pakietach (Search, Login, Onboarding, Account, Settings).
- Wszystko z faz 2–4 nadal obowiązuje:
  - `.defaultIsolation(MainActor.self)`, bez flag upcoming;
  - `…UI` w `#if os(iOS)`, zależności iOS z `.when(platforms: [.iOS])`;
  - wewnętrzna kopia protokołu `ViewModel`;
  - `update` nie woła rodzica, stosu, `SessionManager` ani niczego, co czyta stan ViewModelu: to idzie z efektu;
  - stan trzyma znaczenia, nie teksty;
  - pakiet ekranu nie importuje AppRoot, więc dostaje zamknięcia (`openAlbum`, `onSaved`, …).
- Lokalny `@State` widoku tylko z listy decyzji 14, rozszerzonej o decyzję 4 tej fazy.
- Zero zmian zachowania poza decyzjami tej fazy. Nazwy zdarzeń analityki i parametry zostają.
- Testy: Swift Testing, `Stub…`/`Fake…` w `<Pakiet>TestDoubles.swift`, nazwy w backtickach, bez globali i bez `Graph.current`.
- Po każdym zadaniu:
  - Xcode MCP `BuildProject` dla obu schematów (drugi przez `XcodeSwitchScheme`);
  - `./test` z dotkniętymi pakietami, strażnik i podróże;
  - pokrycie 100% linii w logice dotkniętych pakietów, luki nazwane;
  - wpis `Task 5.N: START <czas>` w ledgerze (`.superpowers/sdd/2026-12-02-reflex-phase-5/progress.md`).

## Review Focus

1. **Wyniki wyszukiwania nie po kolei:** „dr” i „drake” w odstępie 600 ms; odpowiedź na „dr” przychodzi później. Na ekranie zostają wyniki dla „drake”. `update` odrzuca odpowiedź, której zapytanie nie jest bieżące (M5). Test ``an answer for an older query is dropped`` (5.1).
2. **Zamknięcie arkusza w trakcie zapisu:** zapis ulubionych albo profilu kończy się po swipe-down, a Account pokazuje wynik. Po błędzie zapisu ulubionych lista wraca do stanu z serwera (parity 13). Testy ``favorites saved after the sheet closed still reach the account`` i ``a failed favorites save resyncs from the server`` (5.5).
3. **Wylogowanie i usunięcie konta z otwartymi arkuszami:** po `Confirm` wylogowania albo udanym usunięciu konta Settings się zamyka, Account przechodzi w gościa, a prompt Account nie pokazuje się (parity 11, „nie po celowym wylogowaniu”). Test ``logging out from settings closes it and shows the guest without the prompt`` (5.6).
4. **Anulowany arkusz Apple:** anulowanie przy logowaniu i przy usuwaniu konta nie pokazuje błędu i nie loguje `login_failed` innego niż `canceled` (parity 21). Testy ``a cancelled apple sheet is not an error`` (5.2) i ``a cancelled re-auth does not delete and shows no error`` (5.6).
5. **Odtwarzacz zapisany tylko po połączeniu:** odmowa Apple Music zostawia stary odtwarzacz, pokazuje przejście do Ustawień tylko przy `denied`, a w onboardingu nie wpuszcza dalej (parity 20). Test ``a refused apple music keeps the old player and offers settings only when denied`` (5.3).

## Decyzje fazy 5

Zatwierdzone 2026-12-02, wszystkie rekomendacje: 1A (akcje `SignIn` i `Reauthenticated` z testowym poświadczeniem w `./cli`), 2A (`TabNavigator` tworzy ViewModele arkuszy), 3A (`Confirm` trafia do ViewModelu według rodzaju alertu, rejestr zamknięć znika), 4B (tekst formularza profilu lokalnie, w całości w `Save`), 5B (Spotify bez fixtur), 6A (wykonanie natywne, przegląd przed każdym PR-em). Szczegóły na końcu, w „Pytaniach”.

## Gałęzie i PR-y

| PR | Gałąź (od `feature/reflex-phase-5`) | Zadania |
| --- | --- | --- |
| PR 1 | `task/reflex-search` | 5.1 |
| PR 2 | `task/reflex-login-picker` | 5.2–5.3 |
| PR 3 | `task/reflex-account` | 5.4–5.5 |
| PR 4 | `task/reflex-settings` | 5.6–5.7 |
| PR fazy | `feature/reflex-phase-5` → `feature/reflex` | po G5 |

---

## PR 1 · Search

### Task 5.1: `SearchViewModel`

**Pliki:**
- `Presentation/Search/Package.swift`: `.macOS(.v27)`, `Search` (logika: `Analytics`, `IntrospectionKit`, `Models`, `SearchUse`) i `SearchUI` (widoki, katalog, `CoreUI` na iOS).
- Logika: `ViewModel.swift`, `SearchViewModel.swift`, `SearchViewModel+Introspection.swift`. Usuń `SearchDataModel` i jego testy.
- AppRoot: `Route.search(SearchViewModel)` (`screenView(.search)`), `Screens.search(open:)`, korzeń stosu search z `Screens`, fokus wołający `SearchViewModel.focused()`.
- `TabNavigator`: alert `clearRecents` potwierdza `SearchViewModel` (wstęp do decyzji 3; reszta w 5.6).
- `RecentAlbumsSection` pyta o alert przez `presenter.showAlert(.clearRecents)` bez zamknięcia: `Confirm` trafia do ViewModelu.
- `./test` i `GUARDED`: `Presentation/Search`.
- `behavior/search.test.mjs`; fixtura `music.search.<term>` (`albums`, `artists`) w CLI i w skillu.

**Interfejsy:**
- `public final class SearchViewModel: ViewModel`;
- `init(search: GetSearchUseCaseProtocol, recents: GetRecentAlbumsUseCaseProtocol, saveRecent: SaveRecentAlbumUseCaseProtocol, clearRecents: ClearRecentAlbumsUseCaseProtocol, analytics:, debounce: Duration = .milliseconds(500), openAlbum: (String) -> Void, openArtist: (String) -> Void)`;
- `State { query: String; scope: Scope (.albums, .artists); isSearching: Bool; albums: [AppleMusicAlbumData]; artists: [AppleMusicArtistData]; recents: [AppleMusicAlbumData] }`;
- `Action { query(String), scope(Scope), openAlbum(id: String, source: AlbumTapSource), openArtist(id: String), clearRecents }`;
- `func focused()`: pierwszy fokus i każdy następny ładuje ostatnie albumy (jak dzisiejsze `.task` na każdym pojawieniu się).
- Węzeł `Search`: `Query {text}`, `Scope {scope}`, `OpenAlbum {id}` (źródło `searchResult`, a gdy pusty `query`, `searchRecent`), `OpenArtist {id}`, `ClearRecents`.

- [ ] **Krok 1:** Testy `update` (Review Focus 1, parity 18):
  - ``a query waits half a second before searching`` (`debounce: .milliseconds(50)` w teście, zero wywołań przed upływem);
  - ``typing again cancels the search in flight``;
  - ``an answer for an older query is dropped``;
  - ``an empty query clears the results without searching``;
  - ``a failed search shows no results``;
  - ``results are logged with their counts`` (`search` z `albumCount`, `artistCount`);
  - ``opening an album saves it to recents and puts it on top``;
  - ``recents load on every focus``;
  - ``clearing recents logs the confirmation and empties them``;
  - ``a scope change is logged``;
  - ``unknown albums and artists are ignored``;
  - ``the node lists every action``.
- [ ] **Krok 2:** Implementacja. `query` ustawia stan od razu, efekt czeka `debounce` i odpowiada wiadomością `.results(query:, …)`; `update` przyjmuje ją tylko dla bieżącego `query`.
- [ ] **Krok 3:** Testy AppRoot: ``search loads its recents on its first focus``, ``confirming clear recents reaches search``. FAIL, potem PASS.
- [ ] **Krok 4:** Widok `SearchView(viewModel:)` w `SearchUI`: `.searchable(text:)` na bindingu do `state.query`, który wysyła `.query`; zakres przez `.scope`. Bez `.task` i `.onChange`.
- [ ] **Krok 5:** `behavior/search.test.mjs`: szukanie → wyniki, album z wyników → AlbumDetails → wstecz → ten album pierwszy w ostatnich; `ClearRecents` → alert `ClearRecents` → `Confirm` → pusto.
- [ ] **Krok 6:** `BuildProject` obu schematów, plan testów przez MCP, smoke: wpisywanie, zakresy, ostatnie, czyszczenie z alertem. Commit `Turn search into a view model`. Przegląd, poprawki, PR 1.

---

## PR 2 · Prompt logowania i wybór odtwarzacza

### Task 5.2: `LoginPromptViewModel`

**Pliki:**
- `Presentation/Login/Package.swift`: `Login` (logika: `Analytics`, `IntrospectionKit`, `LoginUseCases`, `CoreApp`) i `LoginUI`.
- Logika: `LoginPromptViewModel.swift` (+ węzeł). Usuń `LoginDataModel` i jego testy.
- `LoginUI/LoginPromptView.swift`: przycisk Apple ustawia `request.nonce` ze `state.hashedNonce`, a wynik zamienia na `AppleSignInCredential` albo na znaczenie błędu (`SignInFailure`) i wysyła akcję.
- AppRoot: `AppNavigator` tworzy `LoginPromptViewModel`, gdy prompt się pokazuje, i trzyma go do zamknięcia; węzeł `LoginPrompt` jest odtąd węzłem ViewModelu (`reason`, `hashedNonce`, `isSigningIn`, `failure`).
- CLI (decyzja 1): akcja `SignIn` z testowym poświadczeniem; `FakeFirebaseAuth` przyjmuje je tylko w `./cli`.

**Interfejsy:**
- `nonisolated public enum SignInFailure: String, Encodable, Sendable { canceled, authentication, localStorage, apple, unexpected }` w `Core/CoreApp` (`Presentation.swift`), bo używają go Login i Settings;
- `State { reason: LoginPromptReason; hashedNonce: String?; isSigningIn: Bool; failure: SignInFailure? }`;
- `Action { signIn(AppleSignInCredential), sheetFailed(SignInFailure), dismissFailure, dismiss }`.

- [ ] **Krok 1:** Testy: ``the nonce is hashed and ready before the button shows``; ``a successful sign-in closes the prompt``; ``a cancelled apple sheet is not an error`` (`login_failed` z `canceled`, `failure == nil`); ``each failure is logged with its type and shown`` (parametryzowany: `local_storage_failed`, `authentication_failed`, `apple_error`, `unknown`); ``the node lists every action``.
- [ ] **Krok 2:** Implementacja; teksty błędów przechodzą do `LoginUI` (`SignInFailure` → tytuł i treść).
- [ ] **Krok 3:** Podróże: `a guest rating signs in and sees the play button` (parity 10 do końca), `the account prompt shows once a session and not after logging out` (parity 11, z wylogowaniem przez `do` po 5.6 dopisane w 5.6).
- [ ] **Krok 4:** Build, smoke z prawdziwym Sign in with Apple na urządzeniu (krok USER), commit `Turn the sign-in prompt into a view model`.

### Task 5.3: `MusicPlayerPickerViewModel`

**Pliki:**
- `Presentation/Onboarding/Package.swift`: `Onboarding` (logika) i `OnboardingUI`; `MusicLibraryPermissionExplainerView` idzie do `OnboardingUI`.
- Logika bez `import MusicKit`: `SetSettingsUseCaseProtocol.connectAppleMusic()` zwraca `MusicAccessStatus` (z `MusicAuthorizationInfo`) zamiast `Bool`; testy use case'u zmieniają się razem z nim.
- Logika: `MusicPlayerPickerViewModel.swift` (+ węzeł `PlayerPicker`). Usuń `MusicPlayerPickerDataModel` i jego testy.
- AppRoot: `AppNavigator` w fazie `playerPicker` trzyma ViewModel (tryb `onboarding`); `TabNavigator` tworzy go przy `present(.playerPicker)` (tryb `change`) i zamyka arkusz po udanym wyborze.

**Interfejsy:**
- `State { mode: Mode (.onboarding, .change); current: MusicPlayer?; pending: MusicPlayer?; failure: Failure? (.accessDenied(player), .connect(player), .save); offersSettings: Bool }`;
- `Action { choose(MusicPlayer), openSettings }`;
- `init(mode:, getSettings:, setSettings:, players:, analytics:, onChosen: () -> Void)`.

- [ ] **Krok 1:** Testy (parity 20, Review Focus 5): ``a player is saved only after it connects``; ``a refused apple music keeps the old player and offers settings only when denied``; ``a spotify session already connected skips the web flow``; ``a failed connect or save shows its failure``; ``a choice is logged with its mode``; ``a choice while another is connecting is ignored``.
- [ ] **Krok 2:** Implementacja, zmiana `connectAppleMusic` w `SettingUseCases`.
- [ ] **Krok 3:** Podróże: onboarding zalogowanego bez odtwarzacza (`player.none`) → `PlayerPicker` → `Choose {player: "appleMusic"}` → zakładki; `music.refused` → `failure: accessDenied`, `offersSettings: true`, zostaje na wyborze.
- [ ] **Krok 4:** Build, smoke (onboarding i zmiana z Settings), commit `Turn the player picker into a view model`. Przegląd, poprawki, PR 2.

---

## PR 3 · Account

### Task 5.4: `AccountViewModel` i `AccountGuestViewModel`

**Pliki:**
- `Presentation/Account/Package.swift`: `Account` (logika: `Analytics`, `CoreApp`, `IntrospectionKit`, `Models`, `AccountUseCases`, `LoginUseCases`) i `AccountUI`.
- Logika: `AccountViewModel.swift`, `AccountGuestViewModel.swift` (+ węzły). Usuń `AccountDataModel`, `AccountGuestDataModel` i ich testy.
- AppRoot: `Route.account(AccountViewModel)`, `Route.accountGuest(AccountGuestViewModel)`; `TabNavigator.accountRoot` z `Screens`; fokus wołający `AccountViewModel.focused()`; zmiana odtwarzacza (obserwacja z fazy 4) trafia też do Account.
- CLI: fixtura `music.recentlyPlayed` (lista albumów) dla `FakeMusicKitService.fetchRecentlyPlayedAlbums`.

**Interfejsy:**
- `State { phase: Phase (.loading, .ready, .failed); profile: FirebaseUserProfile?; rated: [AlbumModel]; recentlyListened: [AlbumModel]; favorites: [AlbumModel]; averageRating: Double?; canShareFavorites: Bool; isRefreshing: Bool }`; imię, inicjały i nazwa wyświetlana zostają funkcjami czystymi w logice, liczonymi w widoku;
- `Action { refresh, openAlbum(id: String, section: Section), seeAll(Section), manageFavorites(source: String), editProfile, shareFavorites, openSettings }`;
- `func focused()`: pierwszy fokus ładuje wszystko, następne odświeżają tylko ocenione (parity 15); `func playerChanged(MusicPlayer?)` przeładowuje „ostatnio słuchane” (parity 16).

- [ ] **Krok 1:** Testy: ``the average shows from five ratings, zeros left out`` (parity 12); ``sharing needs exactly four favorites`` (parity 12); ``a refresh changes nothing until every fetch is back`` (parity 14); ``coming back refreshes only the rated albums`` (parity 15); ``a new player reloads the recently listened`` (parity 16); ``spotify recents need premium`` (parity 17); ``a failed section keeps what is shown``; ``taps are logged with their source and section``; węzły obu ekranów.
- [ ] **Krok 2:** Implementacja; `AccountGuestViewModel` ma `signIn` (`guestSignInTap`, `requestLogin(.account)` z efektu).
- [ ] **Krok 3:** Podróże: zalogowany z ocenami i ulubionymi → Account z sekcjami; powrót z albumu → jedno odczytanie ocen; `music.recentlyPlayed` → sekcja „ostatnio słuchane”.
- [ ] **Krok 4:** Build, smoke, commit `Turn the account into a view model`.

### Task 5.5: Ulubione, edycja profilu i karta jako ViewModele arkuszy

**Pliki:**
- Logika: `FavoritesManagerViewModel` (zastępuje `FavoritesManagerModel`), `EditProfileViewModel`, `FavoritesShareViewModel` (+ węzły `FavoritesManager`, `EditProfile`, `FavoritesShare`).
- `TabNavigator`: `present` tworzy ViewModel arkusza (decyzja 2) z zamknięciami do `AccountViewModel` (`saveFavorites`, `saveProfile`); węzeł `Sheet` pokazuje węzeł ViewModelu zamiast samej nazwy.
- Widoki w `AccountUI` czytają ViewModele z `TabNavigator` przez `Presenter` (`presenter.sheet(.favoritesManager)`).

**Interfejsy:**
- `FavoritesManagerViewModel`: `State { working: [AlbumModel]; query: String; results: [AppleMusicAlbumData]; isSearching: Bool; canAddMore: Bool }`, `Action { query(String), add(id:), remove(at: Int), move(from: Int, to: Int), save, cancel }`; wyszukiwanie z debounce i odrzucaniem starych odpowiedzi jak w 5.1;
- `EditProfileViewModel`: `Action { save(firstName: String, lastName: String), editFavorites, cancel }`, `State { isSaving: Bool; canSave(firstName:lastName:) }` (decyzja 4);
- `AccountViewModel.saveFavorites(_:)`, `saveProfile(firstName:lastName:)`: optymistyczne, z resynchronizacją po błędzie (parity 13).

- [ ] **Krok 1:** Testy: ``favorites stop at four``; ``a favorite already chosen is not added twice``; ``favorites saved after the sheet closed still reach the account``; ``a failed favorites save resyncs from the server`` (parity 13); ``a profile with both names empty cannot be saved``; ``a saved profile keeps the player flags untouched``; ``share logs the image tap``; węzły.
- [ ] **Krok 2:** Implementacja.
- [ ] **Krok 3:** Podróże: zarządzanie ulubionymi (`ManageFavorites` → arkusz → `Query` → `Add` → `Save` → Account z czterema → `ShareFavorites` dostępne); błąd zapisu (fixtura z błędem zapisu `users/u1/favorites`) → resynchronizacja.
- [ ] **Krok 4:** Build, smoke (edycja profilu → ulubione → zamknięcie obu, karta, `ShareLink` palcem), commit `Turn the account sheets into view models`. Przegląd, poprawki, PR 3.

---

## PR 4 · Settings

### Task 5.6: `SettingsViewModel`, wylogowanie, usuwanie konta, alerty

**Pliki:**
- `Presentation/Settings/Package.swift`: `Settings` (logika) i `SettingsUI`; `AuthenticationServices` i `CryptoKit` tylko w `SettingsUI` (nonce liczy logika przez use case, skrót SHA-256 przez `CryptoKit` w widoku albo w use case'ie logowania).
- Logika: `SettingsViewModel.swift` (+ węzeł `Settings`). Usuń `SettingsDataModel` i jego testy.
- `TabNavigator`: `present(.settings)` tworzy ViewModel; alert `logoutConfirm` potwierdza `SettingsViewModel`; rejestr `alertAction` i `showAlert(_:onConfirm:)` znikają (decyzja 3), a `Presenter.showAlert` dostaje sam rodzaj alertu.

**Interfejsy:**
- `State { isLoggedIn: Bool; player: MusicPlayer?; analyticsEnabled: Bool; spotify: SpotifyStatus (.notConnected, .connected, .expired); isLoggingOut: Bool; isDeletingAccount: Bool; deleteFailure: Bool; hashedNonce: String? }`;
- `Action { setAnalytics(Bool), changePlayer, logout, confirmLogout, deleteAccount, reauthenticated(AppleSignInCredential), reauthFailed(SignInFailure), close }`.

- [ ] **Krok 1:** Testy (parity 19, 21, Review Focus 3–4): ``turning analytics off withdraws consent``; ``an expired spotify session shows the notice``; ``logout asks to confirm and closes settings once done``; ``logging out from settings closes it and shows the guest without the prompt``; ``deleting the account needs a fresh apple sign-in``; ``a cancelled re-auth does not delete and shows no error``; ``a failed deletion shows the verify error``.
- [ ] **Krok 2:** Implementacja; `TabNavigator` bez rejestru zamknięć.
- [ ] **Krok 3:** Podróże: `OpenSettings` → `Logout` → alert → `Confirm` → AccountGuest bez promptu (parity 11); usuwanie konta z `Reauthenticated` (decyzja 1) → gość; zgoda analityki w Settings.
- [ ] **Krok 4:** Build, smoke (wylogowanie, anulowanie usuwania palcem), commit `Turn settings into a view model`.

### Task 5.7: Sprzątanie, dokumentacja, G5

- `LegacyScreen`, `LegacyNode` i `Route.legacy` znikają; `grep -rn "DataModel" Presentation/*/Sources` pusty.
- Skill `reflex` („The tree today”, fixtury), `CLAUDE.md` (drzewo, `./test`), `DesignSystem.md` (lista lokalnego stanu po decyzji 4).
- „Wyniki fazy 5” w tym planie:

| Kryterium | Próg |
| --- | --- |
| DataModele | zero (`grep`) |
| Lista parity 1–22 | każdy punkt ma nazwany test (tabela punkt → test) |
| QA palcem przepływów systemowych | Sign in with Apple, prompt MusicKit, OAuth Spotify (konto z allowlisty), `ShareLink` — na iPhonie |
| Wyścig nawigacji na żywo | 0/120 |
| Testy | `./test`, plan testów Development; liczba `@Test` nie mniejsza niż przed fazą |

- [ ] **Krok 1:** Sprzątanie i `grep`. Build, `./test`, plan testów przez MCP.
- [ ] **Krok 2:** `navigation-race.mjs 120`, scenariusz QA na żywo.
- [ ] **Krok 3:** Dokumentacja, tabela parity i G5, koszt ekranu w ledgerze.
- [ ] **Krok 4:** Commit `Record G5`. Przegląd, poprawki, PR 4. QA palcem na iPhonie przed PR-em fazy.

---

## Pytania (decyzje fazy 5)

1. **Logowanie i ponowne uwierzytelnienie w `./cli`.** Arkusza Apple nie da się wywołać bez UI, a od niego zależą podróże parity 10 (do końca), 11 i 21.
   - A: węzeł dostaje akcje `SignIn` i `Reauthenticated` z testowym poświadczeniem; w `./cli` przyjmuje je `FakeFirebaseAuth`, a w aplikacji Debug prawdziwy Firebase je odrzuci.
   - B: bez takich akcji; te ścieżki tylko w testach `update` i palcem.
   - **Rekomendacja: A.** Trzy punkty parity dostają podróże, a w aplikacji akcja nic nie otwiera, bo token jest nieprawdziwy.
2. **Kto trzyma ViewModele arkuszy** (Settings, wybór odtwarzacza, edycja profilu, ulubione, karta)?
   - A: `TabNavigator` tworzy je przy `present` i trzyma do `dismiss`; wynik wraca do ekranu przez zamknięcia.
   - B: `AccountViewModel` i `SettingsViewModel` trzymają ich stan jako pod-stany.
   - **Rekomendacja: A.** Arkusz to osobny ekran z własnym węzłem w `ls`; B robi z Account jeden ViewModel na 500 linii.
3. **Alerty po migracji.**
   - A: `TabNavigator` kieruje `Confirm` do ViewModelu według rodzaju alertu; rejestr zamknięć z fazy 3 (`ponytail`) znika.
   - B: rejestr zostaje.
   - **Rekomendacja: A.** Rejestr był oznaczony jako tymczasowy do migracji ekranów.
4. **Tekst wpisywany w formularzu edycji profilu.**
   - A: imię i nazwisko w stanie ViewModelu, każda litera jako akcja.
   - B: tekst wpisywany zostaje lokalnym `@State` widoku i idzie w całości w `Save {firstName, lastName}`; to nowa pozycja na liście decyzji 14. Wyszukiwanie (Search, ulubione) zostaje w stanie, bo debounce jest w Core.
   - **Rekomendacja: B.** Pisanie to prezentacja; Core dostaje gotową wartość, a `canSave` liczy logika.
5. **Spotify w `./cli`.** Spotify nie ma fixtur, a działa tylko dla 5 kont z allowlisty.
   - A: minimalne fixtury Spotify (połączenie, premium, ostatnio słuchane).
   - B: ścieżki Spotify tylko w testach `update` i palcem na koncie z allowlisty.
   - **Rekomendacja: B.** Mniej kodu w CLI dla funkcji, której większość użytkowników nie zobaczy.
6. **Wykonanie?**
   - A: natywnie, jak fazy 2–4, z przeglądem przed każdym PR-em.
   - B: subagent na zadanie.
   - **Rekomendacja: A.**

## Wyniki fazy 5

| Kryterium | Próg | Wynik |
| --- | --- | --- |
| DataModele | zero (`grep`) | 0 — `grep -rn "DataModel" Presentation/*/Sources` pusty; `Graph.current` zostaje do fazy 6 (spec) |
| Lista parity 1–22 | każdy punkt ma nazwany test | 22/22, tabela niżej |
| QA palcem przepływów systemowych | Sign in with Apple, prompt MusicKit, OAuth Spotify, `ShareLink` — na iPhonie | zaliczone na iPhonie 2026-12-05 (Debug z `feature/reflex-phase-5` @ fc6c5aa): Sign in with Apple, prompt MusicKit, OAuth Spotify, arkusze Account i `ShareLink`, wylogowanie, anulowane usuwanie konta |
| Wyścig nawigacji na żywo | 0/120 | 0/120 (Debug, symulator iPhone 17 Pro, album 1567285157) |
| Testy | `./test`, plan testów Development; `@Test` nie mniej niż przed fazą | `./test` zielony, podróże 42; `@Test` 721 → 777; plan Development przez MCP 882/882 (iPhone 17 Pro; symulatora iPhone Duo już nie ma) |

| # | Test (podróż w `behavior/`, reszta to testy Swift) |
| --: | --- |
| 1 | `guest launch skips the credential check` (Splash); podróż `a first-time guest sees the explainer, continues, and is asked for consent on the tabs` |
| 2 | podróże `refused music access still enters the app`, `without Apple Music, home and search explain it while account works` |
| 3 | podróż `three failed fetches still enter the app` |
| 4 | `spotify trouble never blocks launch` (Splash) |
| 5 | podróż `a revoked Apple ID logs out completely and enters as a guest` |
| 6 | podróż `a lost login row is rebuilt from the keychain and the firebase session` |
| 7 | `a failed refresh keeps the feed on screen` (Home); podróż `an empty backend shows the empty state, not a failure` |
| 8 | podróże `zero removes my rating`, `a failed save puts the stars back`; `an older failed save does not roll back a newer rating` |
| 9 | podróż `a rating saved while leaving the album is there when it opens again` |
| 10 | podróż `a guest rating signs in from the prompt and sees the play button` |
| 11 | podróże `a guest walks the tabs and is asked to sign in on the first visit to account only`, `logging out asks first, then shows the guest account without the sign-in prompt` |
| 12 | `the average shows from five ratings, zeros left out`, `favorites stop at four`, `sharing needs exactly four favorites` |
| 13 | podróż `a favorites save that fails puts back what the server has`; `a failed favorites save resyncs from the server` |
| 14 | `a refresh changes nothing until every fetch is back` |
| 15 | podróż `a rating changed on an album from the account shows on the way back`; `coming back refreshes only the rated albums` |
| 16 | `a new player reloads the recently listened` (Account), `a new player reaches the visited account` (AppRoot) — bez podróży: drugi odtwarzacz to Spotify, którego CLI nie ma (decyzja 5) |
| 17 | `spotify recents need premium` |
| 18 | `a newer query drops the answer to the older one`; podróż `a search finds albums and artists, and an opened album tops the recents` |
| 19 | podróże `a first-time guest sees the explainer, continues, and is asked for consent on the tabs`, `analytics consent is withdrawn from settings`; `turning analytics off withdraws consent` |
| 20 | podróż `a refused apple music keeps the user on the picker and offers settings`; `a player is saved only after it connects` |
| 21 | podróże `a deleted account signs out to the guest account`, `a cancelled apple sheet keeps the account and shows no error`; `a cancelled re-auth does not delete and shows no error`, `a cancelled apple sheet is not an error` |
| 22 | podróż `an album opens its artist, goes back, and a second tap on the tab returns to its first screen` |

