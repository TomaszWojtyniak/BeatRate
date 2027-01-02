# BeatRate Design System

Single source of truth for the app's look: colour, type, spacing, surfaces, covers,
motion and how a screen fits any window.

**The idea.** The system draws the app: navigation, bars, buttons, lists, sheets and
backgrounds are native SwiftUI, so Liquid Glass, dark mode, Dynamic Type and the layout on
iPhone, iPhone Duo, iPad and Mac come with them. The brand is in four things only: the
**ink** blue, SF Pro **Expanded** for titles and scores, the lowercase **b** whose bowl is a
record, and the album page that takes the colour of its **sleeve**.

**Rule of thumb:** before you draw anything, look for the native control. Before you type a
number into a view, pick a token from this document. If neither fits, see
"Adding to the system".

Tokens live in `Core/CoreUI/Sources/CoreUI/`; importing `CoreUI` makes them available.

---

## Quick reference

| Category | Tokens | Where |
|---|---|---|
| **Spacing** | `xxs` 4, `xs` 8, `sm` 12, `md` 16, `lg` 20, `xl` 28; page margins: `.scenePadding(.horizontal)` | `DesignSystem.swift` |
| **Radius** | `small` 8, `medium` 10, `large` 16, `card` 24 | `DesignSystem.swift` |
| **Size** | covers, marks, columns, windows (below) | `Layout.swift` |
| **Type** | 15 text roles, 2 symbol roles, `Double.score` | `Typography.swift` |
| **Colour** | `brand`, `ink`, `inkFill`, `coverPlaceholder`, `ratingBadge`, the `sleeve…` set, `errorRed` | `Color+Extension.swift` |
| **Animation** | `quick` 0.2 s, `standard` 0.25 s, `smooth` 0.4 s | `AppAnimation.swift` |
| **Buttons** | `.mainButton(fill:)`, `.sideButton()` | `MainButton.swift` |
| **Covers** | `SectionTitle`, `AlbumCover`, `AlbumCoverImage`, `AlbumRow`, `HomeSectionView`, `SectionAlbumsGridView` | `Views/` |
| **Pieces** | `NoticeView`, `BenefitRow`, `SettingsToolbarItem`, `LogomarkView`, `WordmarkView` | `Views/` |
| **Windows** | `AdaptiveSplit`, `FoldArrangement`, `hasFold`, `.readableContentWidth()`, `.scrollsWhenTooTall()`, `.adaptiveSheet(_:overRegularWidth:)`, `.pageTop()` | `Views/`, `ViewModifiers/`, `Presentation/`, `Platform/` |

---

## Colour

Text, separators and backgrounds are the system's: `.primary`, `.secondary`, `.tertiary` and
no background at all. Don't add a page backdrop.

| Token | Light / dark | Use |
|---|---|---|
| `Color.ink` | `#2337E6` / `#97A4FF` | Text, links, symbols, the app's tint. 4.5:1 or more on the page in both modes. `AccentColor` in the app's assets holds the same pair. |
| `Color.inkFill` | `#2337E6` / `#4A5EF8` | A fill **under white text**: main button, initials, switch, confirm button. |
| `Color.brand` | `#2337E6` in both | Full-screen brand moments: splash, explainer, share card. |
| `Color.ratingBadge` | `#0E1016` | The plate under a rating on a cover. |
| `Color.coverPlaceholder` | grey 30% | Artwork that hasn't loaded. |
| `Color.sleeveDefault` | `#2C3542` | The album page until its artwork's colour is known. |
| `Color.onSleeveSecondary`, `sleeveCard`, `sleeveDivider` | white 80%, black 22%, white 20% | Supporting text, the rating card and lines on a sleeve. |
| `Color.errorRed` | `#C82832` / `#FF5F64` | Error text. |

- `ink` is for what you read, `inkFill` for what you write on. White on `ink` in dark mode
  is unreadable.
- One tint: `RootView` sets `.tint(Color.ink)`. A sheet's confirm button gets
  `.tint(Color.inkFill)`, since its symbol is white.
- `.onSleeve()` on a container makes `.primary` white and `.secondary` white 80%, so
  `.textStyle(...)` works on a sleeve or the brand blue without a colour at each call.

### The sleeve colour

`SleeveColor.extract(from: url)` gives the most colourful quadrant of the artwork, darkened
until white reads on it at 7:1 and supporting text at 4.5:1. Never put text on a colour taken
from artwork any other way.

---

## Type

Apply with `.textStyle(_:)`, or `.textStyle(_:color:)` for another colour (any `ShapeStyle`).
Don't chain a `.foregroundStyle` after it.

| Role | Font | Use |
|---|---|---|
| `display` | `.largeTitle` heavy **expanded** | Album title, wordmark |
| `pageTitle` | `.largeTitle` bold **expanded** | Artist's name, explainer |
| `title` | `.title` bold **expanded** | A sheet, the guest's Library, the share card |
| `section` | `.title2` bold | "New Releases", "Tracks" |
| `score` | 60 pt heavy **expanded** | The rating on the album page |
| `stat` | `.title2` heavy **expanded** | A number with a label under it |
| `value` | `.title3` bold **expanded** | A rating at the end of a row, initials |
| `badge` | `.footnote` bold **expanded** | The rating on a cover |
| `headline` | `.headline` | A row's title, a button's label |
| `artist` | `.title3` semibold | The artist under the album's title |
| `body` | `.body` | Running text |
| `itemTitle` | `.subheadline` semibold | The title under a cover |
| `detail` | `.subheadline`, secondary | Supporting text |
| `captionEmphasis` | `.footnote` semibold | A small label over a number |
| `caption` | `.footnote`, secondary | Helper text, the artist under a cover |
| `icon`, `iconPlaceholder` | `.title3`, 36 pt | Symbols |

- **Expanded is for titles and scores only.** Section titles, rows and buttons are plain SF Pro.
- Every role but `score` and `iconPlaceholder` follows Dynamic Type.
- A rating is always written with `rating.score`: one decimal, in the user's locale.

---

## Spacing, radius, size

| Spacing | Value | Use |
|---|---|---|
| `xxs` | 4 | Tightly related labels |
| `xs` | 8 | Inside a row; a badge from its corner |
| `sm` | 12 | Cover to text in a row; a section's title to its shelf |
| `md` | 16 | Between covers |
| `lg` | 20 | Inside a card; margins of a sheet or a brand screen |
| `xl` | 28 | Between sections of a page |

A page's side margins are the system's: `.scenePadding(.horizontal)`.

| Radius | Value | Use |
|---|---|---|
| `small` | 8 | A cover in a row, the rating badge |
| `medium` | 10 | A cover in a shelf or grid, an app logo |
| `large` | 16 | The album page's large cover |
| `card` | 24 | The rating card, the share card |

Write `.rect(cornerRadius:)`; it is continuous by default.

| Size | Value | Use |
|---|---|---|
| `touchTarget` | 44 | The smallest thing a finger can hit |
| `rowCover`, `avatar`, `playerLogo` | 54, 56, 48 | In rows |
| `shelfCover` | 150 | Shelf and grid covers; `@ScaledMetric`, ×`shelfRegularScale` in a regular width, up to `shelfCoverMax` 260 |
| `artistPhoto` | 150 | An artist's page |
| `mark`, `markLarge` | 72, 120 | The mark on a sheet, on the splash |
| `listColumn` | 320 | Narrowest column of ratings |
| `readableContent` | 560 | Widest column of text; use `.readableContentWidth()` |
| `splitMinWidth` | 560 | Narrowest compact window `AdaptiveSplit` splits |
| `signInButton`, `iconColumn`, `trackNumberColumn`, `trackRow` | 50, 30, 24, 48 | As named |
| `windowMin`, `windowDefault` | 760×520, 1240×820 | The Mac window |

---

## Surfaces and depth

- **Glass belongs to bars and controls**, which the system draws. Content is never on glass:
  no cards around sections, no shadows, no gradients behind a page.
- A page is a `ScrollView` of sections `Spacing.xl` apart, or a native `List` / `Form`.
- The one card is the rating card (`Color.sleeveCard`, `Radius.card`).
- A half-height sheet uses `.adaptiveSheet(...)`: a thick material, so what is under the
  sheet doesn't show through its rows.

## Buttons

```swift
Button { … } label: {
    Text(.guestSignIn).textStyle(.headline, color: .white).frame(maxWidth: .infinity)
}
.mainButton()                       // one per screen
// on a sleeve or the brand blue: .mainButton(fill: .white), label in the sleeve's colour

Button("Edit profile") { … }.sideButton()   // beside a title
```

Everything else is a plain `Button`. A toolbar button has a title *and* a `systemImage`.

## Covers and shelves

```swift
HomeSectionView(name: "New Releases", albums: albums,
                onSelect: { … }, onSeeAll: { … })     // the title leads to "See all" over 10 albums
AlbumCover(url: url, rating: album.userRating)        // clipped, with the user's rating
AlbumRow(album: data, rating: 9.5)                    // in a List or a grid of rows
SectionTitle(name: "Ratings", count: rated.count) { … }  // over your own section: show `seeAllThreshold` albums
```

- The rating badge sits bottom-leading and shows only a real rating, never 0.
- `AlbumCover(isLarge: true)` draws a 1200 px picture over the catalog's 300 px one. Use it
  for the album page's cover only.
- Rating an album is a **number and a slider** (`RatingCard`), never stars or bars: slide,
  lift, saved.
- A page opened from a cover grows out of it (`CoverZoom`, `CoverTaps`; iOS only).

## Empty, failed, loading

`NoticeView` for a whole screen with one way out, `ContentUnavailableView` where there is
nothing to press, `ProgressView("…")` while loading. No custom overlays.

## Animation

`AppAnimation.quick` for state flips, `.standard` for short transitions, `.smooth` for colour
changes. Respect `accessibilityReduceMotion` for anything that moves. To wait, use
`Task.sleep(for:)`.

---

## Logo, icons and assets

- **The mark** is one drawing on a 100-unit square: a stem (14, 8, 18×84, radius 9), a ring
  (centre 60, 64, radius 21, line 14) and a dot (radius 5.5). `AppLogomark.svg` in the app's
  assets is a template image: `LogomarkView` takes the foreground style, `ink` on a page and
  white on the brand blue. It reads the **app target's** catalog, so it is blank in a
  CoreUI-only preview.
- **The name** is text (`WordmarkView`), not a picture.
- **App icons** are Icon Composer files in `App/Resources/`: `AppIcon.icon` (production, white
  on ink blue; navy in dark mode) and `AppIconDev.icon` (development, black on amber with
  "DEV"; amber on black in dark mode). Each target names its own in
  `ASSETCATALOG_COMPILER_APPICON_NAME`. The system derives the tinted, clear and Mac versions
  from their layers. Change the drawing in all three places.

---

## Resizing: iPhone, iPhone Duo, iPad, Mac, any window size

The window can be any size: the compact outer display of iPhone Duo, its large inner display
(tall, wide or partly folded), landscape on any iPhone, an iPad full screen or in a resizable
window, a Mac window. Lay a screen out for the space it gets, never for a device.

- **Tabs** are one `TabView` with `.sidebarAdaptable`: a tab bar on iPhone, a sidebar on iPad
  and Mac, bars on the side on iPhone Duo. Search is a `Tab(role: .search)`.
- **A tab's first page** (Home, Library, Search) has its large title level with the toolbar's
  buttons: `.toolbarTitleDisplayMode(.inlineLarge)`. Pushed pages and sheets use `.inline`.
- **A page of shelves** needs nothing: covers keep their size and more of them fit.
- **A grid** is `GridItem(.adaptive(minimum:))`, never a fixed number of columns.
- **The album page** decides from `AlbumPageLayout` (logic, tested): one column under an
  edge-to-edge sleeve; from 660 pt, or in a short window, the sleeve and rating beside the
  tracks, each scrolling on its own; a small sleeve beside the title where there is little
  height; the sleeve inside its margins where a bar stands beside it.
- **A screen of two parts** (sign-in, guest, explainer) → `AdaptiveSplit { compact }
  primary: { … } secondary: { … }`. Compact: the phone's screen. Wide: side by side. In a
  regular width on iOS 27.1+: either side of the fold.
- **The fold**: a layout across the window is only for `GeometryProxy.hasFold == false`; with a
  fold, put the two columns in a `FoldArrangement`. `hasFold` counts a flat fold too, so
  nothing jumps when the device folds. Don't centre a header in a regular width (the fold runs
  through the middle) or in a compact height (it takes the whole screen). A scrolling column may run across it.
- **Running text** is capped with `.readableContentWidth()`.
- **Fills a portrait iPhone without scrolling** (splash) → `.scrollsWhenTooTall()`.
- **The top bar over scrolling content** fades it out with no hard line: `RootView` sets
  `.scrollEdgeEffectStyle(.soft, for: .top)` app-wide, and `TabsView` hides the system's effect at the bottom,
  where the tab bar's own glass is enough. Don't give a bar a background, or pin
  controls over a scroll view with anything but `.safeAreaBar`, which joins the same fade; one at the bottom needs its own
  `.scrollEdgeEffectStyle(.soft, for: .bottom)`.
  macOS keeps the window toolbar's own straight edge whatever the style; hiding its background
  drops the blur too, and the title gets lost over the covers.
- **Scroll indicators and bounce** are set app-wide on `RootView`: hidden, and
  `.basedOnSize`. The one exception is `.scrollBounceBehavior(.always, axes: .vertical)` where
  `.refreshable` needs a pull (Home, Library).
- **A sheet** → `.adaptiveSheet([.medium, .large], overRegularWidth: isRegularWidth)`, passing
  the width of the view that **presents** it: half height over a phone, a centred form over a
  large window.
- **Size classes** are read as `isRegularWidth` / `isCompactHeight`, which exist on macOS too.

---

## Recipes

### A page of sections

```swift
ScrollView {
    LazyVStack(alignment: .leading, spacing: Spacing.xl) {
        ForEach(sections) { HomeSectionView(…) }
    }
    .scenePadding(.horizontal)
    .pageTop()
    .padding(.bottom, Spacing.lg)
}
.navigationTitle(…)
.toolbarTitleDisplayMode(.inlineLarge)   // a tab's first page: the large title sits level with the toolbar
```

### A screen that can fail

```swift
switch state.phase {
case .loading: ProgressView(String(localized: .artistLoading))
case .failed: NoticeView(title: …, systemImage: …, message: …, button: …) { viewModel.send(action: .retry) }
case .ready: content
}
```

### A brand screen

```swift
content
    .onSleeve()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background { Color.brand.ignoresSafeArea() }
```

---

## A view in Reflex

A migrated screen's view reads its view model's `state` and sends its actions — nothing
else. What it shows, which sheet or alert is up and where navigation stands all live in
Core, so the CLI and `nc` see the same screen. Bind presentation to Core:
`.sheet(isPresented: presenter.binding(.settings))`, `.alert(isPresented:
presenter.binding(.logoutConfirm))`, never a local `@State var isShowing…`.

Local `@State` is allowed only for (spec, decision 14):

- the value under the finger on the rating slider;
- the 1.4 s "Saved" flash;
- the page's colour from `SleeveColor`, and what the album page measures of its window;
- rendering the share card and its `ShareLink`;
- the first and last name being typed in Edit profile — `Save {firstName, lastName}` sends
  them whole, and `canSave` is decided in logic (phase 5, decision 4);
- `openURL`.

Anything else a view wants to remember goes into `State`, or needs a new decision.

---

## Anti-patterns

| Don't | Do |
|---|---|
| A card, glass or shadow around content | Nothing: a section on the page |
| `.background(...)` on a page | The system's background |
| A hand-drawn button, bar, toggle or picker | The native one, `.mainButton()`, `.sideButton()` |
| `.padding(20)`, `cornerRadius: 8` | `Spacing.lg`, `Radius.small` |
| `.font(.system(size: 17, weight: .bold))` | `.textStyle(.headline)` |
| `.textStyle(.x).foregroundStyle(c)` | `.textStyle(.x, color: c)` |
| `.foregroundStyle(.gray)` | `.secondary` |
| White text on `Color.ink` | White text on `Color.inkFill` |
| Stars for a rating | `rating.score`, `RatingCard` |
| `if UIDevice…` or the orientation | The window's size, `isRegularWidth`, `hasFold` |
| `.easeInOut(duration: 0.2)` | `AppAnimation.quick` |

---

## Adding to the system

1. **Is there a native control or an existing token?** Rounding to the nearest is usually fine.
2. **Is it a one-off?** A number used once in one view can stay there, named.
3. **Reused or semantic?** Add it to the right file, document it here, and use it everywhere
   it applies. A new colour comes with a contrast test in `ColorPaletteTests`.

Keep the vocabulary small.
