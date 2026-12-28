# BeatRate Design System

Single source of truth for everything that gives the app its visual identity:
spacing, radii, sizes, strokes, typography, shadows, colours, surfaces, animation.

**Rule of thumb:** if you're typing a magic number into a SwiftUI view (a number
inside `.padding(...)`, `.frame(...)`, `cornerRadius:`, `lineWidth:`,
`.font(.system(size:...))`, etc.) — stop. Pick a token from this document. If no
token fits, decide whether the value is *truly* one-off (rare) or whether the
vocabulary needs a new entry (more common).

All tokens live in `Core/CoreUI/Sources/CoreUI/DesignSystem/`. Importing
`CoreUI` makes them available.

---

## Quick reference

| Category | Tokens | Where |
|---|---|---|
| **Spacing** | `xxs` 4, `xs` 8, `sm` 12, `md` 16, `lg` 20, `xl` 32 | `DesignSystem.swift` |
| **Radius** | `small` 12, `medium` 18, `large` 22, `logomark` 28, `signInButton` 14 | `DesignSystem.swift` |
| **Size** | `connectorIcon` 25, `touchTarget` 44, `thumbnailSmall` 56, `avatar` 84, `logomark` 124, `logomarkInset` 22, `thumbnailLarge` 138, `coverHero` 280, `coverHeroLarge` 340, `shelfItemMin` 140, `shelfPeek` 40, `signInButton` 54, `readableContent` 680, `splitMinWidth` 560, `wordmark` 360, `sidePanel` 440, `windowMin` 800×600 | `Layout.swift` |
| **Halo** | `small` 260, `medium` 300, `large` 320, `meshSecondary` 360, `meshPrimary` 420, `meshReference` 402×874, `meshPrimaryOffset` −160×−240, `meshSecondaryOffset` 160×280 | `Layout.swift` |
| **Blur** | `contentDim` 2, `haloSmall` 36, `haloMedium` 40, `meshStandard` 80 | `Layout.swift` |
| **Stroke** | `hairline` 0.5, `thin` 1, `thick` 3 | `Layout.swift` |
| **Typography** | 23 roles — see below | `Typography.swift` |
| **Shadow** | `low`, `medium`, `high`, `accentGlow`, `accentLift`, `destructive` | `AppShadow.swift` |
| **Animation** | `quick` 0.2s, `standard` 0.25s, `smooth` 0.4s | `AppAnimation.swift` |
| **Colour** | adaptive + fixed accent set | `Color+Extension.swift` |
| **Surface** | `.roundedMaterialBackground(hi:)`, `.meshBackground()`, `.softScrollEdges()` | `RoundedMaterialBackground.swift`, `MeshBackground.swift`, `SoftScrollEdges.swift` |
| **Resizing** | `.readableContentWidth()`, `.scrollsWhenTooTall()`, `AdaptiveSplit`, `FoldArrangement`, `GeometryProxy.hasFold`, `.sectionChrome()`, `ShelfLayout`, `CoverSize`, `FitScale`, `SheetDetents`, `.adaptiveSheet(_:overRegularWidth:)` | `ReadableContentWidth.swift`, `AdaptiveSplit.swift`, `HomeSectionView.swift`, `Fitting.swift`, `SheetDetents.swift` |

---

## Spacing

Use for padding and stack gaps. Six steps on a 4-pt grid.

```swift
.padding(.horizontal, Spacing.lg)              // outer screen edge
VStack(spacing: Spacing.md) { … }              // section gutters
HStack(spacing: Spacing.xs) { icon; label }    // inside a row
```

| Token | Value | Use |
|---|---|---|
| `Spacing.xxs` | 4 | Tight gaps between related labels (title→subtitle), inner pill padding. |
| `Spacing.xs` | 8 | Inside a row (icon-to-label), small chip padding. |
| `Spacing.sm` | 12 | Default `VStack`/`HStack` gutter, typical card-internal spacing. |
| `Spacing.md` | 16 | Section-internal padding, common card padding, glass-container spacing. |
| `Spacing.lg` | 20 | **Outer screen-edge horizontal padding** (the default page gutter), gaps between top-level sections, inner card padding for richer surfaces. |
| `Spacing.xl` | 32 | Bottom safe-area padding, large vertical breathing room (loading HUD vertical pad). |

---

## Radius

```swift
RoundedRectangle(cornerRadius: Radius.large, style: .continuous)
.clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
```

| Token | Value | Use |
|---|---|---|
| `Radius.small` | 12 | Chips, search-row covers, small thumbnails. |
| `Radius.medium` | 18 | AlbumDetails hero cover, intermediate feature surfaces. |
| `Radius.large` | 22 | Section cards, material backgrounds, stat tiles, glass HUDs. |
| `Radius.logomark` | 28 | Splash / Login logomark (Apple-HIG continuous radius). |
| `Radius.signInButton` | 14 | Sign-In-with-Apple button (Apple-HIG continuous radius). |

**Always** use `style: .continuous` (squircle) — never the default rectangular corner.

---

## Size

Fixed component dimensions. Use these for `.frame(width:height:)` of avatars,
thumbnails, touch targets, and hero artwork.

```swift
.frame(width: Size.thumbnailLarge, height: Size.thumbnailLarge)
.frame(width: Size.touchTarget, height: Size.touchTarget)   // any tappable square
.frame(maxWidth: .infinity, maxHeight: Size.signInButton)
```

| Token | Value | Use |
|---|---|---|
| `Size.connectorIcon` | 25 | Third-party service connector icon (Apple Music, Spotify) in Settings rows. |
| `Size.touchTarget` | 44 | Apple HIG minimum tappable area; small chip / button square (e.g. RateAlbum star chip). |
| `Size.thumbnailSmall` | 56 | Search-row album cover. |
| `Size.avatar` | 84 | Account profile avatar. |
| `Size.logomark` | 124 | Login + Splash logomark square. |
| `Size.logomarkInset` | 22 | SF Symbol inset within a gradient icon square (Onboarding permission explainer). |
| `Size.thumbnailLarge` | 138 | HomeSection grid album thumbnail. |
| `Size.coverHero` | 280 | AlbumDetails hero cover. |
| `Size.signInButton` | 54 | Sign-In-with-Apple button height (Apple HIG). |
| `Size.coverHeroLarge` | 340 | AlbumDetails cover beside the title on a tall, regular-width window. |
| `Size.shelfItemMin` | 140 | Narrowest cover in a regular-width shelf or a "See all" grid; decides how many columns fit (`ShelfLayout`, `SectionAlbumsGridView`). |
| `Size.shelfPeek` | 40 | How much of the next cover a shelf shows at its edge. |
| `Size.readableContent` | 680 | Widest a single column grows on a wide window. Use through `.readableContentWidth()`, not in a `.frame` by hand. |
| `Size.splitMinWidth` | 560 | Narrowest compact window (a sheet on iPhone Duo opened tall) that `AdaptiveSplit` shows as two halves rather than the iPhone layout. |
| `Size.wordmark` | 360 | Widest `WordmarkView` draws (splash), so a wide window doesn't push the splash past its bottom edge. |
| `Size.sidePanel` | 440 | A panel that stays put beside a scrolling list in a wide window (the album's cover, title, rating and play link beside its tracks on iPad in landscape). |
| `Size.windowMin` | 800×600 | Smallest Mac window (set once on `RootView`). A Mac window always has a regular width, so narrower would squeeze the album's tracks beside its side panel. |

## Halo

Decorative blurred-circle dimensions used behind avatars / logomarks / mesh
backgrounds. Use `Halo.*` for the diameter and `Blur.*` for the matching blur
radius — see below.

| Token | Value | Use |
|---|---|---|
| `Halo.small` | 260 | Login screen halo behind logomark. |
| `Halo.medium` | 300 | Account profile-card halo behind avatar. |
| `Halo.large` | 320 | Splash screen halo behind logomark. |
| `Halo.meshSecondary` | 360 | Mesh background secondary (blue) halo. |
| `Halo.meshPrimary` | 420 | Mesh background primary (honey) halo. |
| `Halo.meshReference` | 402 × 874 | The window the mesh halos were tuned on (a portrait iPhone). `.meshBackground()` grows the halos and stretches their offsets from it. |
| `Halo.meshPrimaryOffset` | −160 × −240 | Primary halo's centre from the window's centre in `meshReference`; stretched along each axis. |
| `Halo.meshSecondaryOffset` | 160 × 280 | Secondary halo's centre from the window's centre in `meshReference`; stretched along each axis. |

## Blur

| Token | Value | Use |
|---|---|---|
| `Blur.contentDim` | 2 | Content dim while a loading HUD is on top. |
| `Blur.haloSmall` | 36 | Login halo blur. |
| `Blur.haloMedium` | 40 | Splash / Account halo blur. |
| `Blur.meshStandard` | 80 | Mesh background halo blur. |

The mesh halos' **offsets** are tokens because `.meshBackground()` stretches
them with the window. Any other halo offset (e.g. Account's `.offset(y: -80)`)
stays a raw number: 2D positioning of a decorative element on one screen is
per-screen tuning, not a reusable vocabulary entry.

---

## Stroke

Border / hairline / ring widths. Pair with `Color.surfaceStroke` for
adaptive strokes on cards.

```swift
.stroke(Color.surfaceStroke, lineWidth: Stroke.hairline)
.stroke(Color.white.opacity(0.6), lineWidth: Stroke.thick)
```

| Token | Value | Use |
|---|---|---|
| `Stroke.hairline` | 0.5 | Hairline borders, dividers, chip outlines. |
| `Stroke.thin` | 1 | Standard inner highlight or edge stroke. |
| `Stroke.thick` | 3 | Decorative ring (Account avatar conic). |

---

## Typography

Apply via `.textStyle(_:color:)` or `.textStyle(_:foreground:)`. Each role bundles
**font + default colour + tracking**. Override the colour per call site via the
`color:` (Color) or `foreground:` (any `ShapeStyle`) parameter — *do not* chain a
trailing `.foregroundStyle`, the override slot is there to keep colour logic in
one place.

```swift
Text("New Releases").textStyle(.titleSection)
Text("See all").textStyle(.captionEmphasis, color: .accentPrimaryText)
Text("Edit profile").textStyle(.bodyEmphasis, color: .onAccentPrimary)

// For ShapeStyle values (.secondary, .tertiary, materials, gradients):
Text("GENRE").textStyle(.label, foreground: .tertiary)
Image(systemName: "chevron.right").textStyle(.iconRowAccessory, foreground: .tertiary)
```

| Role | Font | Default colour | Use |
|---|---|---|---|
| `displayHero` | 70pt semibold | primaryText | Login wordmark |
| `displayLarge` | 42pt bold | primaryText | Splash wordmark |
| `title` | 32pt bold | primaryText | Album hero title |
| `displayName` | 28pt bold | primaryText | Account profile-card display name |
| `avatarInitials` | 34pt rounded bold | primaryText | Account profile-card avatar initials |
| `titleSection` | `.title2` bold | primaryText | Section headers ("New Releases", "Recent") |
| `statValue` | `.title2` rounded bold | primaryText | Stat-tile numbers |
| `statValueCompact` | 26pt rounded bold | primaryText | Account mini-stats, RateAlbum value |
| `captionValue` | `.caption2` rounded bold | primaryText | Compact rounded-bold number on chips over artwork (Home rating chip). |
| `bodyEmphasis` | `.subheadline` semibold | primaryText | Button labels, list-row titles, primary actions |
| `body` | `.subheadline` | primaryText | Body copy, descriptions, supporting text |
| `secondaryDetail` | `.title3` medium | primaryText | Album artist, secondary detail text |
| `captionEmphasis` | `.footnote` semibold | secondaryText | Chip labels, accent links ("See all", "Clear") |
| `caption` | `.footnote` | secondaryText | Secondary metadata, helper text |
| `label` | `.caption2` rounded semibold | secondaryText | **UPPERCASED** tile labels ("RATING", "RELEASED") |
| `mono` | `.caption2` monospaced | secondaryText | Build / version strings |
| `iconLabel` | `.caption2` semibold | primaryText | Small SF Symbol paired with a label (e.g. StatTile leading icon) |
| `iconChip` | 11pt semibold | primaryText | SF Symbol leading a caption chip (e.g. genre chip) |
| `iconRowAccessory` | 12pt semibold | primaryText | List-row trailing accessory (e.g. chevron) |
| `iconAction` | 20pt bold | primaryText | SF Symbol inside an action chip (e.g. RateAlbum star chip) |
| `iconRating` | `.title3` | primaryText | Interactive rating stars |
| `iconPlaceholder` | 36pt | primaryText | Placeholder SF Symbol for album thumbnails |
| `iconHero` | 50pt | primaryText | Placeholder SF Symbol behind a hero cover (AlbumDetails) |

Do **not** hand-roll `.font(.system(size:weight:))` — if you need something not
covered here, add a role rather than freelancing.

### SF Symbol icons via typography

SF Symbols (`Image(systemName:)`) are sized via `.font` in SwiftUI, so they
share the typography vocabulary. Apply `.textStyle(.iconChip)` (or any
icon-named role) directly to an `Image(systemName:)`. Tracking is a no-op on
symbols; pass `color:` explicitly when the icon shouldn't use the role default.

---

## Shadow

Apply via `.appShadow(_:)`. Six tiers across three roles; do **not** hand-roll
`.shadow(color:radius:x:y:)`.

```swift
.appShadow(.medium)         // a raised tile that is not glass
.appShadow(.high)           // hero artwork
.appShadow(.accentGlow)     // honey CTA glow
.appShadow(.destructive)    // red logout
```

| Tier | Use |
|---|---|
| `.low` | Search rows, chips, album thumbnails (subtle 1-layer). |
| `.medium` | Raised tiles that are not glass (2-layer ambient + crisp). Glass cards carry no shadow. |
| `.high` | Hero artwork, large featured surfaces (heavy 2-layer). |
| `.accentGlow` | Honey-tinted lift for primary CTAs (Edit profile pill, Rate star chip, avatar ring). |
| `.accentLift` | Large honey lift on dark backgrounds (splash/login logomark, home Hero card). |
| `.destructive` | Red glow for destructive CTAs (Settings logout). |

---

## Animation

Three named curves. Use for `withAnimation { … }` and `.animation(_:value:)`.

```swift
withAnimation(AppAnimation.quick) { showFlash = true }
.animation(AppAnimation.smooth, value: artworkTint)
```

| Token | Curve | Use |
|---|---|---|
| `AppAnimation.quick` | 0.20s ease-in-out | State flips (loading blur, opacity toggles, snap-in flashes). |
| `AppAnimation.standard` | 0.25s ease-in-out | Short transitions ("Saved" flash fade-out). |
| `AppAnimation.smooth` | 0.40s ease-in-out | Value-driven crossfades, colour swaps. |

For waiting (not animating), use `Task.sleep(for: .seconds(N))` — never
`nanoseconds:`.

---

## Colour

Defined in `Color+Extension.swift`. All adaptive colours auto-pick light/dark
variants via `UIColor`'s dynamic provider.

### Surfaces & text (adaptive)
- `Color.backgroundColor` — page background.
- `Color.primaryText` / `Color.secondaryText` — main / supporting text.
- `Color.primaryTextOnDark` / `Color.secondaryTextOnDark` — **fixed-light** text
  for permanently-dark surfaces (splash/login on dark gradient). Use these whenever the surface beneath is fixed-dark, since the
  adaptive `primaryText` would turn dark in light mode and vanish.

### Primary accent (honey yellow #E6B655 — same in both modes)
- `accentPrimary` — stars, CTAs, brand highlights. Not for links or a label on honey.
- `accentPrimaryDeep` — gradient bottom stop, pressed states.
- `accentPrimaryText` (adaptive) — honey **text and links** on light surfaces: a deep honey in light
  mode (4.5:1 on the page background, where the brand honey reads at about 1.7:1), the brand honey in
  dark mode. The album's artist link, "Show all", "See all", "Clear" and "Share" use it.
- `onAccentPrimary` — the **label on a honey fill**, brand navy in both modes (6.7:1 or more; cream or white
  stays near 2:1). Honey pills use it, and so does the label of a honey `.borderedProminent` button.
- `accentPrimarySoft` (18%) — accent halos behind avatars/ratings.
- `accentPrimaryTint` (10%) — subtle stat-tile background washes.
- `accentPrimaryGlow` (50%) — drop-shadow glow under primary CTAs.
- `accentPrimaryGradient` — vertical primary→deep gradient, fill for accent buttons.

### Secondary accent (blue, adaptive)
- `accentSecondary` — date/time/links, "rated count" stat.
- `accentSecondarySoft` — backdrop halo in mesh background.
- `accentSecondaryTint` — "Released" stat-tile background.

### Decorative gradients
- `backgroundGradient` — full-bleed dark sapphire→navy gradient (Splash, Login).
- `avatarConic` — Account profile avatar conic ring.

### Misc
- `albumPlaceholderColor` — placeholder behind loading album artwork.
- `errorRed` — error text.
- `glassTintOnMedia` — fixed-dark tint for Liquid Glass over album art (keeps the rating chip's white/honey content legible on light covers).

---

## Surfaces

### `.roundedMaterialBackground(hi:)` — the universal section card

Liquid Glass (iOS 26) backdrop, with no drop shadow. Use this whenever
content needs to sit in a "card" — section containers, stat tiles, profile
cards, anything that should feel like a raised surface.

```swift
content
    .padding(Spacing.lg)
    .roundedMaterialBackground()           // regular glass
    .padding(.horizontal, Spacing.md)      // outer screen-edge inset
```

Pass `hi: true` to add a faint honey tint for hero/profile tiles (currently
unused — most tiles use plain glass).

Glass draws its own edge and depth, so the card has no shadow — do not add one.
A drop shadow under glass reads as a grey smudge on the light mesh, and a wide
one spreads far on a large screen (iPhone Duo).

### `.meshBackground()` — page backdrop with halos

Soft honey halo top-left + soft blue halo bottom-right over `systemBackground`.
Provides texture for Liquid Glass tiles to refract.

```swift
ScrollView { … }
    .meshBackground()
```

The mesh is `.drawingGroup()`'d for performance — blurs are computed once and
reused. Avoid putting it on screens that don't host glass tiles (it's not free).

### `.softScrollEdges()` — scroll edges of a full-page scroll view

Soft Liquid Glass scroll edge effect on all edges, so the navigation/tab bars
and the scrolling content fade into each other. Put it on every full-page
`ScrollView`/`List` instead of spelling out `.scrollEdgeEffectStyle(…)`.

```swift
ScrollView { … }
    .softScrollEdges()
```

### `GlassEffectContainer` — group adjacent glass tiles

When stacking multiple `.roundedMaterialBackground()` cards, wrap them in a
`GlassEffectContainer` matched to the stack spacing. The container helps the
renderer batch glass passes.

```swift
GlassEffectContainer(spacing: Spacing.md) {
    LazyVStack(spacing: Spacing.md) { … }
}
```

## Resizing — iPad, iPhone Duo, landscape, any window size

The window can be any size: the compact outer display of iPhone Duo, its large
inner display (opened tall or wide, partially folded), landscape on any iPhone,
an iPad full screen, in Split View, Slide Over or a resizable Stage Manager window.
Lay screens out for the space they get, never for a device.

- **Wide window, one column** → `.readableContentWidth()` on the column (inside
  the `ScrollView`, outside the cards). Cards stop at `Size.readableContent` and
  centre; nothing changes on a compact width.
- **Fills a portrait iPhone** (hero + `Spacer`s, no scroll) → `.scrollsWhenTooTall()`
  on the whole content, so it scrolls in a short window and stays as is otherwise.
- **Two columns when there's room** → a regular width that is also wider than
  tall (`@Environment(\.horizontalSizeClass)` plus the shape read with
  `.onGeometryChange`), never the device, screen size or orientation. A compact
  width stays one scrolling column even in landscape (iPhone, iPhone Duo closed
  as a tent): two columns there squeeze the cards under the vertical tab bar. Put the columns in a
  `FoldArrangement` (iOS 27.1+, an `HStack` before that): it places them side by
  side or stacked by the shape of the window, splits the screen rather than the
  safe area so each half stays clear of the fold, and hands each half the safe
  area it overlaps. Each column scrolls on its own and clips, so stacked halves
  never draw into each other. Both columns start at the top, level with each other.
- **A screen of two parts that fills a portrait iPhone** (onboarding, login, guest)
  → `AdaptiveSplit { compact } primary: { … } secondary: { … }`. Compact and tall:
  `compact` as is, unless the window is at least `Size.splitMinWidth` wide (a sheet
  on iPhone Duo opened tall), which gets one centred block. Wide: the two parts side
  by side. Regular (iOS 27.1+): the two parts in a `FoldArrangement`, side by side
  when wide and one above the other, split at the fold, when tall (the laptop pose).
  A compact window that the fold crosses (that sheet, partially folded) puts the
  two parts on either side of the fold.
- **Controls or a title that must stay off the fold** in a view you lay out
  yourself → read `GeometryProxy.reservedRegions(kind: .division)` (iOS 27.1+) and
  keep the content on one side, as `AdaptiveSplit` does (`FoldSplit`). A scrolling
  column may run across the fold.
- **A layout that would cross the fold** (a header across the window) → only where
  `GeometryProxy.hasFold` is false (read it with `.onGeometryChange`). It counts the
  fold while it is flat too (`.includeInactive`), so the layout doesn't jump when
  iPhone Duo is folded; where there is a fold, use the two columns in a `FoldArrangement`.
- **A side panel beside a long list in a wide window** (the album on iPad in
  landscape) → two scrolling columns in an `HStack`: the panel `.frame(width:
  Size.sidePanel)` with the cover, title, the card and the main action; the list beside
  it runs the rest of the width (`.readableContentWidth(nil)`) and shows everything
  instead of collapsing. Each column scrolls on its own, so the panel stays in view. Where there is a
  fold (`GeometryProxy.hasFold`), the panel and the list go into the two sides of a
  `FoldArrangement` instead, and the panel measures its width for the cover.
- **Sections of covers** → `HomeSectionView` + `.sectionChrome()`. Compact: a card.
  Regular: a full-width shelf, as Apple Music has, sized by `ShelfLayout`, that
  scrolls on to the screen's edge (`.scrollClipDisabled()`).
- **Grid of covers** ("See all") → `GridItem(.adaptive(minimum: Size.shelfItemMin))`,
  never a fixed column count: two columns on an iPhone, more on a large screen,
  with covers the size of a shelf's.
- **Page backdrop** → `.meshBackground()` grows its halos with the window
  (`Halo.meshReference`) and stretches their offsets along each axis on its own,
  so a large or landscape screen is tinted to its corners.
- **A cover or row that has to fit its column** → `CoverSize.hero(inColumn:)` /
  `CoverSize.besideTitle(inColumn:)` for an album cover, `FitScale.toFit(natural:available:)`
  to shrink a fixed-width row (the stars) rather than clip it. Measure the column with
  `.onGeometryChange`; both fall back to the full size until it is measured.
- **Scroll indicators and bounce** are set app-wide on `RootView`:
  `.scrollIndicators(.hidden)` and `.scrollBounceBehavior(.basedOnSize)` on both
  axes, so content that fits the screen doesn't move. Don't turn either back on in
  a screen; the one exception is a vertical `.always` where `.refreshable` needs
  to be pulled (Home, Account).
- **A sheet with a `.medium` detent** → `.adaptiveSheet([.medium, .large], overRegularWidth: isRegularWidth)`,
  passing `isRegularWidth` of the view that presents it (inside the sheet it is the
  sheet's own, which can be compact over a regular window). Over a regular window a `.medium` sheet
  sits at the bottom of the screen, mostly empty glass; `[.large]` (`SheetDetents.detents`) makes it a
  centred form sheet. The sheet gets the page background: the glass of a half-height card shows
  what is under it through its rows (a yellow button as a blur behind a link).
- **Toolbar buttons** get a title *and* a `systemImage` (`Button(title, systemImage:)`):
  iPhone Duo can show bars vertically, and an item without an icon is left out there.

```swift
ScrollView {
    VStack(spacing: Spacing.md) { … }
        .padding(.horizontal, Spacing.md)
        .readableContentWidth()
}
```

---

## Recipes

Common view shapes built entirely from design-system tokens. Copy these as
starting points.

### Section card (the everywhere-card)

```swift
HomeSectionView(name: "New Releases", albums: …, selectedAlbum: $selected)
    .padding(Spacing.lg)
    .roundedMaterialBackground()
    .padding(.horizontal, Spacing.md)
```

### Stack of cards in a scroll view

```swift
ScrollView {
    GlassEffectContainer(spacing: Spacing.md) {
        LazyVStack(spacing: Spacing.md) {
            ForEach(items) { item in
                ItemCard(item)
                    .padding(Spacing.lg)
                    .roundedMaterialBackground()
                    .padding(.horizontal, Spacing.md)
            }
        }
        .padding(.bottom, Spacing.lg)
    }
}
.softScrollEdges()
.meshBackground()
```

### Section header with accent link

```swift
HStack(alignment: .firstTextBaseline) {
    Text(title).textStyle(.titleSection)
    Spacer()
    Text("See all").textStyle(.captionEmphasis, color: .accentPrimaryText)
}
```

### Stat tile

```swift
StatTile(label: "Rating",
         systemImage: "star.fill",
         iconColor: .accentPrimary,
         tint: .accentPrimaryTint) {
    Text("8.4").textStyle(.statValue)
}
```

The label is uppercased and rendered in `.label` style automatically.

### Primary CTA pill (honey gradient)

```swift
Button(action: action) {
    Text("Edit profile")
        .textStyle(.bodyEmphasis, color: .onAccentPrimary)
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.xs)
        .background(Capsule().fill(Color.accentPrimaryGradient))
        .appShadow(.accentGlow)
}
.buttonStyle(.plain)
```

### Album thumbnail (small / large)

```swift
// Search row
AsyncImage(url: url) { … }
    .frame(width: Size.thumbnailSmall, height: Size.thumbnailSmall)
    .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
    .appShadow(.low)

// HomeSection grid
AsyncImage(url: url) { … }
    .frame(width: Size.thumbnailLarge, height: Size.thumbnailLarge)
    .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
    .appShadow(.low)
```

### Rating chip (over artwork)

`RatingChip` is a Liquid Glass capsule (honey `★` + one-decimal score) pinned to
the top-trailing corner of a cover. The glass carries a fixed-dark tint
(`.glassEffect(.regular.tint(Color.glassTintOnMedia), in: Capsule())`) so the
white number and honey star stay legible over light covers. The star uses
`.iconChip`, the number `.captionValue` (rounded-bold) in `.primaryTextOnDark`.
Overlay it on the **clipped** cover and gate it on a real rating — never render
`★ 0.0`.

```swift
cover
    .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
    .overlay(alignment: .topTrailing) {
        if let userRating = album.userRating, userRating > 0 {  // hide when unrated
            RatingChip(rating: userRating)
                .padding(Spacing.xs)                            // ~snug inset from the corner
        }
    }
    .appShadow(.low)
```

### List row text block (title + subtitle)

```swift
VStack(alignment: .leading, spacing: 1) {       // 1pt is fine for tight pairs
    Text(album.title).textStyle(.bodyEmphasis).lineLimit(1)
    Text(album.artist).textStyle(.caption).lineLimit(1)
}
```

### Loading HUD

```swift
content.loading(isLoading, message: "Saving…")
```

`LoadingView` already handles glass material, blur on content, animation curve.

### Hero mark (Splash / Login / permission screens)

Never rebuild the halo-plus-rounded-square chrome by hand — use `LogomarkView`.
It renders the mark at `Size.logomark` (124) on a blurred `accentPrimarySoft`
halo with `.appShadow(.accentLift)`; pass a larger halo for full-screen moments.

```swift
LogomarkView()                                            // Login — brand mark
LogomarkView(halo: Halo.large, haloBlur: Blur.haloMedium) // Splash
LogomarkView(style: .yellow)                              // gold-on-transparency variant
WordmarkView()                                            // the "BeatRate" name
```

| View | Renders | Use for |
|---|---|---|
| `LogomarkView` | Mark artwork clipped to `Radius.logomark`. `.fullColor` is the app icon on its own navy tile; `.yellow` is gold-on-transparency. | The brand mark itself — Splash, Login, onboarding. |
| `WordmarkView` | The `AppNameLogomark` wordmark. No intrinsic size cap — it fills the width it's given, so constrain it at the call site. | Spelling out the app name. |

Both read artwork from the **app target's** asset catalog via `Bundle.main`,
so they render blank in a CoreUI-only SwiftUI preview. Preview them from an
app-target view instead.

**`WordmarkView` pins `colorScheme` to `.dark` on purpose.** The wordmark asset
has light and dark variants and iOS chooses on the *device's* appearance, but
every screen showing it sits on the hard-coded-navy `backgroundGradient`. Without
the override, a device in light mode gets the near-black "Beat" on a dark
backdrop. If the brand backdrop ever becomes appearance-adaptive, drop the
override at the same time.

---

## A view in Reflex

A migrated screen's view reads its view model's `state` and sends its actions — nothing
else. What it shows, which sheet or alert is up and where navigation stands all live in
Core, so the CLI and `nc` see the same screen. Bind presentation to Core:
`.sheet(isPresented: presenter.binding(.settings))`, `.alert(isPresented:
presenter.binding(.logoutConfirm))`, never a local `@State var isShowing…`.

Local `@State` is allowed only for (spec, decision 14):

- the live preview while dragging the rating stars;
- the 1.4 s "Saved" flash;
- cover colours from `ArtworkColors`;
- rendering the share card and its `ShareLink`;
- the first and last name being typed in Edit profile — `Save {firstName, lastName}` sends
  them whole, and `canSave` is decided in logic (phase 5, decision 4);
- `openURL`.

Anything else a view wants to remember goes into `State`, or needs a new decision.

---

## Anti-patterns

If you find yourself writing any of these, stop and pick a token instead.

| Don't | Do |
|---|---|
| `.padding(20)` | `.padding(Spacing.lg)` |
| `VStack(spacing: 12)` | `VStack(spacing: Spacing.sm)` |
| `cornerRadius: 22` | `cornerRadius: Radius.large` |
| `.frame(width: 138, height: 138)` | `.frame(width: Size.thumbnailLarge, height: Size.thumbnailLarge)` |
| `lineWidth: 0.5` | `lineWidth: Stroke.hairline` |
| `.font(.system(.subheadline, weight: .semibold))` | `.textStyle(.bodyEmphasis)` |
| `.shadow(color: .black.opacity(0.10), radius: 8, …)` | `.appShadow(.medium)` |
| `.easeInOut(duration: 0.2)` | `AppAnimation.quick` |
| `Task.sleep(nanoseconds: 1_400_000_000)` | `Task.sleep(for: .seconds(1.4))` |
| `.background(Color(red: 0.5, green: 0.4, …))` | `.background(Color.accentPrimaryTint)` (or define a token) |
| `.foregroundStyle(.gray)` | `.foregroundStyle(Color.secondaryText)` |
| Chained `.foregroundStyle` after `.textStyle` | `.textStyle(.role, color: ...)` |

When a value genuinely **doesn't** belong to the system (e.g. one screen's halo
position, gradient tuning stops, icon glyph sizes inside chips), keep it as a
raw number locally — but be honest with yourself: most magic numbers belong in
the system.

---

## Adding to the system

If you need a value the system doesn't have:

1. **Check if it's a one-off.** A frame size used once for a unique decorative
   blob doesn't need to be tokenized.
2. **Check if rounding to an existing token works.** `padding(.top, 14)` →
   `Spacing.sm` (12) is usually fine.
3. **If it's reused or semantic, add a token.** Add the constant to the
   appropriate file in `Core/CoreUI/Sources/CoreUI/DesignSystem/`. Update this
   document. Migrate existing call sites.

Keep the vocabulary small. The whole design system is currently ~40 tokens —
adding more should be deliberate.
