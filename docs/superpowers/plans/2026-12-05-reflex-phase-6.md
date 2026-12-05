# BeatRate → Reflex, faza 6: sprzątanie, dokumentacja, pomiary

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Cel:** Z kodu znika klej przejściowy (`Graph.current`, prezentacja w `SessionManager`, martwe zależności i komentarze). Dokumentacja opisuje jeden rodzaj ekranu. Liczby końcowe stoją obok wyjściowych, a każde odstępstwo od celu ma nazwę (G6). Potem `feature/reflex` idzie do `development`.

**Architektura:**
- **Prompt logowania należy do `AppNavigator`.** `SessionManager` zostaje źródłem faktów o sesji: `isLoggedIn`, celowe wylogowanie i jednorazowy auto-prompt Account. Nie trzyma już flagi arkusza ani powodu.
  - Ekrany proszą o logowanie przez zamknięcie `requestLogin(LoginPromptReason)`, które dostają od `Screens`.
  - `TabNavigator` pyta sesję, czy auto-prompt jest jeszcze do wzięcia, i jeśli tak, prosi o logowanie tym samym zamknięciem.
- **`Graph.current` znika.** Nic go nie czyta od fazy 5. Graf trzyma tylko `BeatRateApp`.
- Poza tym żadnych zmian architektury. To faza usuwania.

**Stos:** jak w fazie 5. Swift 6.4.2, Xcode 27.2, SwiftPM, Swift Testing, Observation, Node 22.

**Spec:** `docs/superpowers/specs/2026-11-24-reflex-migration-design.md`, sekcje:
- „Faza 6”;
- „Testy i weryfikacja” (strażnicy, liczby wyjściowe i cele, scenariusz QA na żywo);
- „Zmiany w dokumentacji i konwencjach”.

## Global Constraints

- **Gałęzie.** Gałąź zadań wycinamy z `feature/reflex` dopiero po merge'u #66. Sprawdź to przed wycięciem: `gh pr view 66 --json mergedAt`. Układ gałęzi zależy od decyzji 2.
- **Zero zmian zachowania** poza decyzjami tej fazy. Wszystkie 42 podróże i plan testów Development przechodzą bez zmian w asercjach. Wyjątek: testy kleju, który znika (nazwane w zadaniu).
- **Reguły z faz 2–5 nadal obowiązują:**
  - `.defaultIsolation(MainActor.self)`;
  - `…UI` w `#if os(iOS)`;
  - `update` nie woła rodzica ani `SessionManager`: to idzie z efektu;
  - stan trzyma znaczenia;
  - pakiet ekranu nie importuje AppRoot.
- **Nowych pakietów nie tworzymy.** Edycje istniejących `Package.swift` są dozwolone.
- **Po każdym zadaniu:**
  - Xcode MCP `BuildProject` dla obu schematów (drugi przez `XcodeSwitchScheme`, potem powrót na `BeatRate Development`);
  - `./test`;
  - 100% linii w logice dotkniętych pakietów, luki nazwane;
  - wpis `Task 6.N: START` / `complete` w ledgerze `.superpowers/sdd/2026-12-05-reflex-phase-6/progress.md`.
- **Plan testów Development** przez MCP `RunAllTests` na symulatorze iPhone 17 Pro (iPhone Duo już nie istnieje).

## Review Focus

1. **Auto-prompt Account po przeniesieniu stanu** (parity 11):
   - gość przy pierwszej wizycie w Account dostaje prompt dokładnie raz;
   - prompt zamknięty gestem nie wraca przy ponownym fokusie;
   - po celowym wylogowaniu i po usunięciu konta promptu nie ma;
   - zalogowanie przy otwartym prompcie go zamyka.
   Testy: ``a guest focusing the account tab is prompted once per session``, ``the account auto-prompt is claimed once per session``, ``a deliberate logout leaves no prompt to claim``, ``signing in closes the login prompt``; podróże w `tabs` i `settings` bez zmian (6.1).
2. **Prompt z gwiazdek** (parity 10): gość dotykający gwiazdek dostaje prompt z powodem `rating`, a po zalogowaniu widzi przycisk odtwarzania. Podróż `a guest rating signs in from the prompt and sees the play button` bez zmian (6.1).
3. **Unieważnione Apple ID przy starcie** (parity 5): pełne wylogowanie jak ręczne, bez promptu Account przy pierwszej wizycie. Podróż `a revoked Apple ID logs out completely and enters as a guest` plus nowa asercja w niej: po `selectTab account` węzeł to `AccountGuest`, nie `LoginPrompt` (6.1).
4. **Start bez `Graph.current`**: aplikacja Debug startuje na symulatorze i na iPhonie, a `nc` pokazuje `Home` (6.2, krok QA na żywo).
5. **Usunięte zależności pakietów**: oba schematy budują się w Xcode, `./test` buduje każdy pakiet na macOS, a strażnik importów jest zielony (6.2).

## Decyzje fazy 6

Zatwierdzone 2026-12-05, wszystkie rekomendacje: 1A (`Screens(graph:requestLogin:)` ze słabą referencją do nawigatora), 2A (jedna gałąź `task/reflex-cleanup` do `feature/reflex`, potem `feature/reflex` → `development`), 3A (pięć drobnych z tabeli w 6.3), 4A (strażnik źródłowy `#if DEBUG` w `./test`), 5A (wykonanie natywne). Szczegóły na końcu, w „Pytaniach”.

## Gałęzie i PR-y

Według rekomendacji decyzji 2:

| PR | Gałąź | Zadania |
| --- | --- | --- |
| PR fazy | `task/reflex-cleanup` (od `feature/reflex`) → `feature/reflex` | 6.1–6.4 |
| PR końcowy | `feature/reflex` → `development` | po G6, merge robi użytkownik |

---

### Task 6.1: Prompt logowania w `AppNavigator`, `SessionManager` bez prezentacji

**Pliki:**
- `Core/CoreApp/Sources/CoreApp/SessionManager.swift`:
  - usuń `isPresentingLoginPrompt`, `loginPromptReason`, `requestLogin(reason:)` i `autoPromptForAccountIfNeeded()`;
  - dodaj `claimAccountAutoPrompt() -> Bool`;
  - popraw komentarze o `AppDataModel` i `AppView`.
  - `LoginPromptReason` zostaje w CoreApp.
- `Presentation/AppRoot`:
  - `AppNavigator`: stan promptu bez `Observations` na sesji; `func requestLogin(_ reason: LoginPromptReason)`; zamknięcie promptu przy `loginStateChanged(true)`.
  - `Screens`: przekazuje zamknięcie `requestLogin` do ekranów.
  - `TabNavigator`: fokus `accountGuest` → `if session.claimAccountAutoPrompt() { requestLogin(.account) }`, z efektu.
- `Presentation/Account`: `AccountGuestViewModel` bierze `requestLogin` zamiast `session`.
- `Presentation/AlbumDetails`: `AlbumDetailsViewModel` bierze `requestLogin`; `session` zostaje tylko do `isLoggedIn`.
- Testy: CoreApp, AppRoot, Account i AlbumDetails, w tym ich `TestDoubles`.
- `behavior/launch.test.mjs`: asercja z Review Focus 3.

**Interfejsy:**
- `SessionManager.claimAccountAutoPrompt() -> Bool`:
  - `true` tylko raz na sesję;
  - tylko dla gościa;
  - nigdy po `userDidLogout()`.
- `AppNavigator.requestLogin(_ reason: LoginPromptReason)`:
  - wysyła `Message.loginRequested(reason)`;
  - `update` ignoruje prośbę zalogowanego.
- `Screens` dostaje `requestLogin: (LoginPromptReason) -> Void`, ustawiane przez `AppNavigator`. Mechanika wynika z decyzji 1.
- `AccountGuestViewModel.init(analytics:requestLogin:present:)`.
- `AlbumDetailsViewModel.init(…, session:, requestLogin:, …)`, reszta parametrów bez zmian.

- [ ] **Krok 1: Testy, które muszą upaść.**
  - CoreApp:
    - ``the account auto-prompt is claimed once per session``;
    - ``a deliberate logout leaves no prompt to claim``;
    - ``a signed-in user has no prompt to claim``.
  - AppRoot:
    - ``a requested login shows the prompt with its reason``;
    - ``a signed-in user's login request is ignored``;
    - ``signing in closes the login prompt``;
    - ``a guest focusing the account tab is prompted once per session``, przepisany na nowe API.
  - Account: ``sign in asks for the account prompt``.
  - AlbumDetails: ``a guest tapping the stars is asked to sign in for rating``, przepisany na zamknięcie.
  - Podróż: asercja z Review Focus 3.
- [ ] **Krok 2:** `./test Core/CoreApp Presentation/AppRoot Presentation/Account Presentation/AlbumDetails`. Oczekiwane: błędy kompilacji albo czerwone testy z kroku 1.
- [ ] **Krok 3:** Implementacja według „Interfejsów”. `grep -rn "isPresentingLoginPrompt\|requestLogin(reason\|autoPromptForAccountIfNeeded" --include=*.swift .` ma zwrócić pusto.
- [ ] **Krok 4:** `./test`, oba buildy MCP. Oczekiwane: wszystko zielone, podróże 42/42.
- [ ] **Krok 5:** Commit `Move the login prompt from the session into the app navigator`.

### Task 6.2: `Graph.current`, zależności i komentarze

**Pliki:**
- `Domain/Composition/Sources/Composition/Graph.swift`: usuń `current`.
- `Presentation/AppRoot/Sources/AppRoot/BeatRateApp.swift`: usuń przypisanie `Graph.current`.
- `Presentation/AppRoot/Tests/AppRootTests/AppNavigatorTests.swift`: usuń `#expect(Graph.current === app.graph)`. Test kleju, który znika; wpis w ledgerze.
- `Package.swift` pakietów z `Presentation/*`, `Data/*`, `Domain/*`: usuń zależności, których żaden plik targetu nie importuje.
  - Znane z ledgerów: Home→AlbumDetails/Account, Search→AlbumDetails/ArtistDetails, Account→AlbumDetails, AlbumDetails→ArtistDetails, `MusicKitService` (target bazowy)→Analytics.
  - Odwrotnie: dopisz bezpośrednie zależności tam, gdzie target importuje moduł tylko przez inny (LoginUI, OnboardingUI, SettingsUI: FirebaseService, CoreApp, Models).
- `DatabaseFirebaseService`: usuń nieużywany `AnalyticsManager` z `init` i z `Graph`.
- Nieaktualne komentarze: `GetSplashUseCase.swift:178`, `SplashViewModel.swift:154`, `Graph.swift`.
- `App/Production/BeatRateTestPlan.xctestplan`: usuń nieistniejący `TabBarTests`.

**Interfejsy:** `DatabaseFirebaseService.init(crashLogger:database:)` bez `analytics`.

- [ ] **Krok 1:** `git grep -n "Graph.current\|AppDataModel\|AppView\b\|legacy DataModel" -- '*.swift'`. Oczekiwane przed zmianą: trafienia z listy. Po zmianie: pusto.
- [ ] **Krok 2:** Zależności zdejmujemy po jednej. Na każdą zmianę: `swift build --package-path <pakiet> --scratch-path .build/logic` na macOS, a na koniec oba buildy MCP. Zależność, bez której build pada, zostaje i dostaje linię w ledgerze.
- [ ] **Krok 3:** `./test`, oba buildy MCP, `RunAllTests`. Oczekiwane: zielone, a liczba testów w planie mniejsza najwyżej o usunięte testy kleju.
- [ ] **Krok 4:** Commit `Drop the transitional graph, unused dependencies and stale comments`.

### Task 6.3: Drobne z ledgerów faz 2–5

Zakres według decyzji 3. Rekomendowana lista A, każdy punkt z testem, który najpierw upada:

| Drobne | Test |
| --- | --- |
| `TabNavigator` `onDeleted` zamyka `.settings` bez sprawdzenia tożsamości | ``a deletion finishing after settings closed does not close a reopened one`` |
| `sha256` zdublowany w `DeleteAccountViewModel` i `LoginPromptViewModel` | ``the nonce hash matches SHA-256`` przy `AppleSignInCredential.hashedNonce(_:)` w FirebaseService |
| `saveProfile` bez id użytkownika nic nie loguje (legacy logowało) | ``a profile save without a user is reported`` |
| `FakeMusicKitService` zwraca `hasSubscription` przy odmowie | ``refused access has no subscription`` (CLI) |
| `State.analyticsConsent` w węźle `App` nie widzi zmiany z Settings | ``consent changed in settings shows on the app node`` |

Pozostałe drobne z ledgerów zostają jako nazwane odstępstwa w „Wynikach fazy 6”. To wyścigi odziedziczone po legacy i szczegóły CLI bez wpływu na użytkownika.

- [ ] **Krok 1:** Testy z tabeli (RED), potem poprawki (GREEN), `./test`.
- [ ] **Krok 2:** Commit `Fix the small leftovers the phase reviews deferred`.

### Task 6.4: Dokumentacja, strażnik Release, pomiary, G6

**Pliki:**
- `CLAUDE.md`:
  - wzmianka o „iPhone Duo” zamieniona na iPhone 17 Pro;
  - „Dependency Injection” bez `Graph.current`;
  - opis sesji (`SessionManager` = fakty, prompt w `AppNavigator`).
- `.claude/skills/reflex/SKILL.md`: „The tree today” i prompt logowania po 6.1.
- `AGENTS.md`, `README.md`: sprawdzone wobec tabeli „Zmiany w dokumentacji i konwencjach”, poprawione, jeśli coś się rozjechało.
- `test`: strażnik Release ze specu. `IntrospectionServer` występuje w `App/` tylko wewnątrz `#if DEBUG` (sprawdzenie skryptem). Sposób według decyzji 4.
- Ten plan: „Wyniki fazy 6”.

- [ ] **Krok 1:** Strażnik.
  - Najpierw upada na pliku z `IntrospectionServer` poza `#if DEBUG`: plik tymczasowy, potem usunięty.
  - Potem zielony.
- [ ] **Krok 2:** Pomiary do tabeli:
  - `@Test` (było 584, potem 777);
  - podróże;
  - DataModele;
  - `static let shared` i `.shared` aplikacji (bez `URLSession` i `UIApplication`);
  - `import SwiftUI` w logice;
  - `.task` + `.onAppear` w widokach;
  - prezentacja sterowana `@State`;
  - czas `./test` i czas najdłuższej podróży (`node --test` raportuje `duration_ms`).
- [ ] **Krok 3:** Scenariusz QA na żywo ze specu na symulatorze, `navigation-race.mjs 120`, `RunAllTests`.
- [ ] **Krok 4:** Commit `Record G6`. Przegląd świeżym recenzentem, jedna runda poprawek, PR fazy.
- [ ] **Krok 5:** Po merge'u PR-u fazy: PR `feature/reflex` → `development` z podsumowaniem faz 0–6. Merge robi użytkownik.

---

## Wyniki fazy 6

Stan przed fazą, zmierzony 2026-12-05 na `feature/reflex-phase-5` @ d82f6d9:

| Miara | Wyjściowo (spec) | Cel | Przed fazą 6 | Po fazie 6 |
| --- | --: | --: | --: | --: |
| `@Test` w Swift | 584 | ≥ 584 | 777 | 779 (+ argumenty: RunAllTests 878) |
| Podróże zachowania | 0 | ≥ 22 | 42 | 42 |
| DataModele | 13 | 0 | 0 | 0 |
| `static let shared` | 16 | 1 | 1 (`CrashLogger`) | 1 (`CrashLogger`) |
| `.shared` aplikacji poza testami | 92 | ≈ 0 poza `CrashLogger.shared` | 4, wszystkie `CrashLogger.shared` | 2, oba `CrashLogger.shared` |
| `import SwiftUI` w logice | 22 | 0 | 0 | 0 |
| `.task` + `.onAppear` w widokach | 33 | ≤ 3 | 2 (`AlbumCoverImage`, serwer Debug) | 4: wcześniejszy pomiar pominął dwa. `AlbumCoverImage`, kolory okładki w `AlbumDetailsView`, render karty w `FavoritesShareView`, serwer Debug. Żaden nie ładuje stanu ekranu |
| Prezentacja sterowana `@State` | 20 | 0 | 0 (wszystko przez `presenter.binding` i trasy) | 0 (`ErrorAlert` w CoreUI bierze binding od wołającego) |
| Czas jednej podróży | — | < 1 s | do zmierzenia | mediana 54 ms; 41 z 42 < 1 s, najdłuższa 1,26 s (ocena zapisana przy wyjściu z albumu). Cały `./test` 172 s |
| Strażnik Release (`IntrospectionServer`) | — | w `./test` | brak, tylko `#if DEBUG` w kodzie | w `./test`: źródłowy (decyzja 4A), upadł na pliku próbnym (`#else` i poza `#if`) |

**G6, 2026-12-05.** `./test` zielony (735 testów Swift w pakietach logiki + 42 podróże), `RunAllTests` 878/878, oba schematy budują się przez MCP. QA na żywo w symulatorze: `nc` pokazuje `Home`, `OpenAlbum`/`Rate` (gość → `LoginPrompt` z powodem `rating`)/`goBack`/`selectTab account` (auto-prompt raz, drugi raz `AccountGuest`) podążają za komendami; `navigation-race.mjs 1567285157 120` → 0/120 zgubionych ekranów. Gesty palcem (krok 3 scenariusza) robi użytkownik na urządzeniu.

Nazwane odstępstwa: strażnik Release jest źródłowy, nie `strings` na binarce (decyzja 4A); `saveProfile` bez użytkownika raportuje przez statyczny `CrashLogger` bez testu (singletonu nie podmieniamy w testach); pozostałe drobne z ledgerów faz 0–5 zostają (decyzja 3A).

## Pytania (decyzje fazy 6)

1. **Jak `Screens` dostaje `requestLogin` od `AppNavigator`?** `Screens` powstaje przed nawigatorem, w jego `convenience init`.
   - A: `Screens(graph:requestLogin:)` z zamknięciem, które woła słabą referencję do nawigatora ustawioną zaraz po `init` (`weak var navigator` w małym pudełku, jak `weak var own` w `TabNavigator.present`).
   - B: `SessionManager` zostawia jedno zdarzenie „poproszono o logowanie”, które `AppNavigator` obserwuje; prezentacja i tak znika z sesji, bo flaga i powód są w nawigatorze.
   - C: zostawić `SessionManager` jak jest i nazwać to odstępstwem od specu.
   - **Rekomendacja: A.** Sesja przestaje znać arkusze, a wzorzec słabej referencji już jest w kodzie. B zostawia pośrednika, którego spec każe usunąć.
2. **Gałęzie.** Spec mówi: faza 6 to 1 PR.
   - A: jedna gałąź `task/reflex-cleanup` prosto do `feature/reflex`, bez gałęzi fazy, a po G6 PR `feature/reflex` → `development`.
   - B: jak w fazach 2–5: `feature/reflex-phase-6` i PR-y zadań do niej.
   - **Rekomendacja: A.** Przy jednym PR-ze gałąź fazy to pusty krok. Przegląd i tak jest jeden, przed PR-em.
3. **Ile drobnych z ledgerów naprawiamy?** Ledgery faz 0–5 mają ponad 40 odroczonych drobnych; część jest już nieaktualna (np. późny wybór w pickerze, naprawiony przez zamykanie arkuszy z kontrolą tożsamości w fazie 5; pliki plist po testach już nie istnieją).
   - A: pięć z tabeli w 6.3 (wpływ na użytkownika, dane albo zgodność z legacy), resztę nazywamy w „Wynikach”.
   - B: wszystkie wciąż aktualne.
   - C: żadnych, tylko klej i dokumentacja.
   - **Rekomendacja: A.** Pięć zmian z testami mieści się w jednym PR-ze. Reszta to wyścigi odziedziczone po legacy i szczegóły fake'ów CLI, których koszt przewyższa zysk.
4. **Strażnik Release.** Spec chce sprawdzenia, że binarka Release nie zawiera `IntrospectionServer` (`nm` albo `strings`). Build Release wymaga `xcodebuild` z `-configuration Release`, a budujemy tylko przez MCP.
   - A: strażnik źródłowy w `./test`: w `App/` każde wystąpienie `IntrospectionServer` jest między `#if DEBUG` a `#endif`. Odstępstwo od specu nazwane w „Wynikach”.
   - B: jednorazowo zbudować Release przez MCP (zmiana konfiguracji schematu `BeatRate` na czas sprawdzenia) i `strings` na binarce, bez strażnika w `./test`.
   - C: oba.
   - **Rekomendacja: A.** Działa przy każdym `./test` bez zmiany schematu, a `#if DEBUG` jest dokładnie tym, co usuwa serwer z Release.
5. **Wykonanie?**
   - A: natywnie, jak fazy 2–5, z przeglądem przed PR-em.
   - B: subagent na zadanie.
   - **Rekomendacja: A.**
