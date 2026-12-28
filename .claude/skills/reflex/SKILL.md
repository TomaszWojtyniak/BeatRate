---
name: reflex
description: Use when exploring, testing or changing BeatRate's Reflex screens — run the headless app (./cli, ls/do), add fixtures, migrate a DataModel to a view model with an introspection node, write behavior journeys, or drive the Debug app over localhost:7777.
---

# Reflex in BeatRate

Migrated screens run headlessly. Each is a view model exposed as a node (name, state as JSON, actions). Read and drive the app through that contract, not through pixels. Every screen is a view model now; a sheet without one would show as a leaf with only `dismiss`.

## Run

```sh
./cli                                   # a fresh guest on behavior/fixtures/catalog.discovery.json
./cli behavior/fixtures/device.signedIn.json behavior/fixtures/catalog.discovery.json
./test Presentation/Splash              # that package's tests, the import guard, then every journey
```

One command per line:

```
ls                          # the focused node: name, state JSON, actions
wait 300                    # let effects run for 300 ms (piped input arrives at once)
do Continue                 # an action without input
do AllowAnalytics           # actions of every node on the path are available at the focus
do dismiss                  # camelCase = lent by a container (the login sheet)
events                      # the analytics events logged so far (CLI only, not the Debug server)
{"cmd":"ls"}                # JSON lines get one-line JSON answers (what behavior/sdk.mjs uses)
```

Piped commands arrive at once and effects only run while the CLI waits, so give them time: `printf 'wait 300\nls\ndo Continue\nwait 300\nls\n' | ./cli …`. `wait <ms>` is the CLI's own command. `ok` means the action was accepted, not that it changed anything; `update` decides. For anything longer, write a journey (it polls). Exit code 3 with `network violation: …` on stderr means a request had no fixture.

The Debug app answers the same protocol and the UI follows:

```sh
printf 'ls\n' | nc -w 1 127.0.0.1 7777
```

## The tree today

`App` (the `AppNavigator`; no actions) → the login sheet `LoginPrompt` while it is up (`SignIn`, `AppleSheetOpened`, `SheetFailed {failure}`, `DismissFailure`, `MaybeLater`, and `dismiss` for the swipe-down; state `reason`, `hashedNonce`, `isSigningIn`, `failure`). `SignIn` uses a test credential that only the CLI's fake auth accepts (signs in as `u1`; add `signin.ready` so the launch after it passes), else `AnalyticsConsent` (`AllowAnalytics`, `DenyAnalytics`) while it covers the tabs, else the screen: `Splash` / `MusicExplainer` (`Continue`), `Onboarding` on a first launch (`Start`, `HaveAccount`, `Back`, `ChoosePlayer {player}`, `Connect`, `ContinueWithoutHistory`, `ContinueWithoutMusic`, `OpenSettings`, `ToggleAlbum {id}`, `Query {text}`, `RateAlbums`, `SkipAlbums`, `Rate {rating}`, `Next`, `SkipAlbum`; state `step` = `welcome`/`player`/`access`/`albums`/`rate`/`save`, `player`, `failure`, `recent`, `known`, `selected`, `rateIndex`, `ratings`; its `save` step shows the `LoginPrompt` node with `reason: "onboarding"`), `PlayerPicker` (`Choose {player}`, `OpenSettings`; state `mode`, `current`, `pending`, `failure`, `offersSettings` — a player is saved only once it connects), or `TabBar` (`selectTab {tab}`; an unknown tab is refused with the list).

`TabBar` (the `TabNavigator`) → the first that is up: an alert (`LogoutConfirm`, `ClearRecents`: `Confirm`, `Cancel`), the top sheet (`Settings`, `PlayerPicker`, `DeleteAccount`, `EditProfile`, `FavoritesManager`, `FavoritesShare`: `dismiss`; a sheet with a view model shows its node: `PlayerPicker` in mode `change`, which closes itself once a player is chosen; `FavoritesManager` (`Query {text}`, `Add {id}` from the results, `Remove {index}`, `Move {from, to}` with SwiftUI's offsets, `Save`, `Cancel`; state `working`, `query`, `results`, `isSearching`); `EditProfile` (`Save {firstName, lastName}`, `EditFavorites` opens `FavoritesManager` over it, `Cancel`; state `firstName`, `lastName`, `isSaving`); `FavoritesShare` (`ShareImage`, `Close`; state `name`, `albums`); `Settings` (`SetAnalytics {enabled}`, `ChangePlayer` opens `PlayerPicker`, `Logout` raises `LogoutConfirm`, whose `Confirm` signs out to `AccountGuest` without the prompt, `DeleteAccount`, `Close`; state `isLoggedIn`, `player`, `analyticsEnabled`, `spotifyExpired`, `isLoggingOut` — a guest has only the toggle, `ChangePlayer` and `Close`); `DeleteAccount` (`AppleSheetOpened`, `Reauthenticated` with the CLI test credential deletes `u1` and signs out, `ReauthFailed {failure}`, `Cancel`; state `hashedNonce`, `isDeleting`, `failure`)), `MusicAccessUnavailable` (`OpenSettings`) on Home and Search without Apple Music, else the selected tab's `Stack` (`goBack`) → its top screen:

- `Home` (`OpenAlbum {id}`, `SeeAll {section}`, `Refresh`, `Retry`): `phase` `idle` until its first focus, then `loading`/`ready`/`empty`/`failed`; every later focus reloads quietly. `unrated` (listened to, not rated) and `rated` are the user's own shelves above `sections`; a guest's `rated` are the ratings from the onboarding, which move to the account on sign-in.
- `SectionGrid` (`OpenAlbum {id}`): `title` (`{"named":{"name":…}}` or `{"artist":{"kind":…}}`), `analyticsName`, `source`, `albums`.
- `AlbumDetails` (`Rate {rating}`, `OpenArtist`, `ToggleTracklist {expanded}`, `Play`, `Retry`): `albumId`, `phase`, `myRating`, `savedRating`, `hasLoadedRating`, `saves`, `isLoggedIn`, `player`, `playUrl`. A guest's `Rate` opens `LoginPrompt` with `reason: "rating"`.
- `ArtistDetails` (`OpenAlbum {id}`, `SeeAll {section}` with `latestRelease`/`albums`/`singles`, `Retry`): `source` (`{"artistId":…}` or `{"albumId":…}`), `phase`, `artist`, `sections`.
- `Search` (`Query {text}`, `Scope {scope}`, `OpenAlbum {id}`, `OpenArtist {id}`, `ClearRecents`): `query`, `scope`, `isSearching`, `albums`, `artists`, `recents`. Results arrive 500 ms after the last `Query`; `OpenAlbum` opens from the results, or from the recents while the query is empty; `ClearRecents` raises the `ClearRecents` alert, whose `Confirm` clears.
- `Account` (`Refresh`, `OpenAlbum {id, section}`, `SeeAll {section}` with `favorites`/`recentlyListened`/`ratings`, `ManageFavorites`, `EditProfile`, `ShareFavorites`, `OpenSettings`): `phase`, `hasLoaded`, `isRefreshing`, `profile`, `favorites`, `rated`, `recentlyListened`. Loads all on the first visit, then reads the ratings again on every return to the tab's root (an album rated meanwhile shows).
- `AccountGuest` (`SignIn`, `OpenSettings`): no state. `SignIn` opens `LoginPrompt` with `reason: "account"`.

Navigation is Core state: a push is a `Route` on a `StackNavigator`, a sheet or alert an `AppSheet` / `AppAlert` (CoreApp) on the `TabNavigator`. Screen views are logged when a route comes on top or a sheet is presented, not from `onAppear`.

- **A new pushed screen**: a `Destination` case (where screens ask to go), a `Route` case holding its view model, `Screens` building it with its dependencies and the `open` closures it needs (a screen package cannot import AppRoot, so it takes closures like `openAlbum`), its view in `StackView`, and the route's child node in `StackNavigator+Introspection.swift`. Identity is the view model's: the same album opened twice is two screens.
- **A new sheet or alert**: an `AppSheet` / `AppAlert` case, where it may open in `TabNavigator.canPresent`, its screen view in `AppSheet.screenView`, its view model built by `Screens` in `TabNavigator.present` (kept in `sheetModels`, and its confirmed alert routed in `confirmAlert`). The view takes `@Environment(\.presenter)`, reads its model with `presenter.model(.x)` and binds `.sheet(isPresented: presenter.binding(.x, over: parent))` / `.alert(isPresented: presenter.binding(.y))`; alert buttons answer with `presenter.answerAlert(_:)`.

## Fixtures

JSON files in `behavior/fixtures/`, merged in order: later files win leaf by leaf, `null` removes a key, arrays replace. Unknown keys, unknown values and wrong types are refused with their path. Compose small files instead of copying big ones.

| Key | Drives |
| --- | --- |
| `db` | the RTDB tree (export shape): `sections`, `albums`, `album_ratings`, `users` (`users.<uid>.profile`, `.user_ratings.<albumId>` `{rating, timestamp}`, `.favorites` `[albumId]`; `account.u1` fills u1, `account.fourFavorites` gives it four, `db.favoritesFail` fails their save) |
| `dbFailures.reads` / `.writes`, `dbDelayMs`, `dbWriteDelayMs` | failing paths (exact), delay of every RTDB call, delay of writes only |
| `music.authorization`, `music.answer` | Apple Music access before / after the system prompt: `notDetermined`, `denied`, `restricted`, `authorized` (default) |
| `music.subscription`, `music.albums.<id>` | subscription flag; catalog albums (`title`/`artist` must match `db`) |
| `music.artists.<id>`, `music.albumArtists.<albumId>` | catalog artists; which artist an album belongs to (for `OpenArtist` on an album) |
| `music.search.<term>` | what a search for exactly that term finds: `{"albums": [...], "artists": [...]}` |
| `music.recentlyPlayed` | the account's Apple Music recently listened albums, in order (`account.u1` has one) |
| `device.firebaseUid`, `device.keychain.appleUserID`, `device.appleIDState` | Firebase session, Keychain Apple ID, `authorized`/`revoked`/`notFound`/`transferred` |
| `device.loggedInUserId`, `device.defaults` | the SwiftData login row; UserDefaults (`analyticsConsent`, `mainMusicPlayer.<uid>`, a guest's under `guest`, `hasFinishedOnboarding`). Without `analyticsConsent` and `hasFinishedOnboarding` (`onboarding.done`) a guest starts in the onboarding |
| `knownAlbums` | ids of the albums the onboarding offers besides the history (default none) |
| `timing.retryDelayMs` | the splash's retry delay (default 0) |

Spotify has no fixtures yet: any Spotify request is a violation.

## Migrate a screen

1. A journey in `behavior/` first, with its fixtures.
2. `<Name>ViewModel` in the package's logic target: `@Observable public final class`, `State` (Encodable, meanings not texts), public `Action`, internal `Message` (`.viewAction` + effect results), `update` as the only writer. Copy the internal `ViewModel` protocol into the module. Load in `init`. Effects are `Task`s that `send(message:)`; callbacks into a parent run from an effect, never inside `update` (a parent that redraws reads the state mid-write: exclusivity crash).
3. `<Name>ViewModel+Introspection.swift`: one PascalCase action per `Action` case, always listed; inputs are `nonisolated struct <Action>Input: IntrospectionInput`.
4. The parent creates it (today `AppNavigator`), never a view.
5. Views in the `<Name>UI` target (`#if !LOGIC_ONLY`, iOS and macOS), reading `state`, sending actions, built from design-system tokens.
6. Tests of `update` (transitions and no-ops); add the package to `./test` and its logic sources to the guard. Delete the old DataModel and its tests once every case has moved.

Reference: `Presentation/Splash` (screen) and `Presentation/AppRoot` (navigator, root).

## Write a journey

```js
const s = session(t, 'device.guest', 'onboarding.done', 'catalog.discovery', 'music.undecided');
await s.see('MusicExplainer');
await s.do('Continue');
await s.see('AnalyticsConsent');
await s.do('Rate', { rating: 10 });
await s.see('AlbumDetails', { savedRating: 10 });                   // each key deep-equals the state's
await s.see('Account', (state) => assert.equal(state.profile.firstName, 'Ada')); // anything else
```

- One journey per fixture set.
- `do` only sends the action (and rejects if it's refused); the `see` after it checks the result.
- Expect something the action changes; an expectation already true before it proves nothing.
- `see` polls `ls` for up to 2 s, then fails with the last state seen. Read it before touching code.
- An action whose only effect is an analytics event is checked with `await s.eventCount('event_name')` (or `s.events()`); events are logged only with consent (`consent.given`).
- `session(t, …)` closes the CLI when the test ends: a violation caused by the last step shows on the next command.
