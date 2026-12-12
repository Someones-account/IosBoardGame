# Conventions and Extension Guide

The codebase is intentionally small and uses file-local conventions rather than formal modules. Follow the existing patterns to keep it consistent.

## File organization

- **Model/persistence/business rules:** `Backend.swift`.
- **Shell and navigation:** `AppShell.swift`; also contains `RulebooksScreen`.
- **One file per major screen:** Dashboard, Match History, Match Logger, Match Result, Matchmaker, Settings, Dice Roller.
- **Transient UI models** live beside their screen (`HistoryFilter`, bracket types).
- **Shared components** are currently defined in `MatchLoggerScreen.swift`; see below.
- Use `// MARK: -` sections to group types and view components.

## Naming

- Screens use noun names (`Dashboard`, `MatchHistoryScreen`, `MatchResultScreen`) and sheets use `…Sheet`.
- View models are `final class …ViewModel: ObservableObject`.
- Store methods are imperative: `save`, `update`, `delete`, `addGame`, `createPlayer`.
- Domain record types use the `…Record` suffix (`ParticipantRecord`, `MatchRecord`).
- Persisted collections use plural lower-case JSON filenames: `games.json`, `players.json`, `matches.json`.

## SwiftUI patterns

- Views are structs; mutable local state uses `@State`, screen-owned state uses `@StateObject`.
- Shared stores are observed directly:
  ```swift
  @ObservedObject private var matchStore = MatchStore.shared
  ```
- Navigation comes from `@EnvironmentObject private var router: AppRouter`.
- Add `.accessibilityLabel`, `.accessibilityHint` and `.accessibilityAddTraits` to icon-only buttons and selectable rows.
- Provide `#Preview` for new screens. Supply `.environmentObject(AppRouter())` when the screen needs routing. Store singletons initialize themselves in previews.
- Avoid `NavigationStack` at the root; the app uses tab visibility plus overlay ZStack state.
- Prefer `withAnimation` for local visual changes; the root overlay animates its own transitions.

## Theme and colors

`Theme` and `Color` extensions live in `MatchLoggerScreen.swift`:

```swift
Theme.background, Theme.card, Theme.accent, Theme.ink, Theme.muted,
Theme.field, Theme.stroke, Theme.tabBar, Theme.badgeBg, Theme.badgeText,
Theme.shadow, Theme.avatarPalette
```

Use dynamic colors:

```swift
Color(light: 0xFBF8F3, dark: 0x161210)
```

`MyApp` applies `.preferredColorScheme` from `AppSettings.darkMode`; the dynamic UIColor providers then resolve the correct variant. Do not use `.white`/`.black` for surfaces or text unless intentionally scheme-independent (for example, white text on a colored avatar).

Screen-local palettes are acceptable for strongly styled screens (`DashboardPalette`, `DicePalette`, `MatchmakerStyle`), but should derive from `Theme` where a shared token exists.

## Shared components

Defined in `MatchLoggerScreen.swift` unless noted:

| Component | Purpose |
|---|---|
| `Theme` | Shared color tokens |
| `Color(hex:)`, `Color(light:dark:...)` | Color helpers |
| `PlayerAvatarGlyph` | Avatar symbol or initial inside a colored circle |
| `AvatarPickerStrip` | Optional avatar picker for new players |
| `FieldBackground` | Rounded field background modifier |
| `AddPlayerSheet` | Existing/new player picker |
| `AddGameSheet` | Create a game |
| `EditMatchSheet` | Edit an existing match |
| `Card` | Private logger card container |
| `CardCaption` | Uppercase section caption |
| `LoggedMatch.winners/winnerText/scoreLine` | Display helpers in `MatchHistoryScreen.swift` |

When a component is needed by a third screen, promote it to a small shared file rather than duplicating it. The current theme location is a known coupling; moving `Theme` into its own file is a safe refactor.

## Store and persistence conventions

- Stores are `final class …Store: ObservableObject` with a `static let shared`.
- Collections are `@Published private(set)`. Mutations happen through store methods.
- Persist after every mutation. Match mutations use rollback:
  ```swift
  let previous = matches
  matches.insert(match, at: 0)
  do { try persist() } catch { matches = previous; throw error }
  ```
- Loading uses `RecordStorage.loadItems` and its `.missing/.loaded/.failed` result.
- Never write directly to JSON from a view; go through a store.
- New persisted model fields must be optional or decoded with a default in a custom decoder. Otherwise existing `games.json`/`players.json`/`matches.json` files fail to decode and are moved aside as corrupt.
- Bump `Schema.version` only with a corresponding migration; there is no migration framework today.
- Preserve unresolved `MatchRecord`s in `MatchStore.orphans` when changing save logic.

## Settings conventions

- Preferences belong in `AppSettings` and are persisted to `UserDefaults` via `didSet`.
- Set defaults in `AppSettings.init`.
- Use `.preferredColorScheme`, `.dynamicTypeSize` and `.environment(\.font, ...)` at the app root rather than applying them per screen.

## Adding a new tab

1. Add a case to `AppTab` and an SF Symbol in `icon`.
2. Add a `page(.yourTab) { YourScreen() }` in `RootView`.
3. Add the item to `AppTabBar.item(...)` in the desired order.
4. Add the screen to the docs and provide a preview.

## Adding an overlay screen

1. Add a case to `AppRouter.Overlay`.
2. Add `openX`/`closeX` methods that set and clear `overlay`.
3. Add a switch case in the overlay ZStack in `RootView`.
4. Add a back/close button to the screen.
5. Ensure the screen uses `Theme` and has bottom padding for the tab bar.

## Adding a match field

1. Add the field to `LoggedMatch` and `Participant`/`MatchRecord` as appropriate.
2. Update `MatchRecord.init(_:)` and `resolved(games:players:)`.
3. Update `MatchService.makeMatch`.
4. Update the logger and edit sheet UI.
5. Update CSV and backup output if the field is user data.
6. Make decoding backward-compatible (optional field or custom `decodeIfPresent`).
7. Update `DATA_MODEL.md` and `SCREENS.md`.

## Adding a new player avatar

1. Add a case to `PlayerAvatar`.
2. Add its label and SF Symbol.
3. Add a selection option automatically through `allCases` in `AvatarPickerStrip`.
4. Add the case to any exhaustive switches.

## Testing and verification

There is no test target. When adding logic:

- Extract pure logic where possible (`MatchService`, `BracketBuilder`, `HistoryFilter`).
- Prefer a small unit-test target before relying on visual checks.
- At minimum, check:
  - JSON round-trips for new fields.
  - Empty/missing file behavior.
  - Match validation and winner auto-selection.
  - Filter combinations.
  - Bracket advancement with byes and odd participant counts.
- The project is developed in Xcode with iOS 27 simulators; this repository's Linux review environment can only syntax-check Swift files.

## Formatting style

- Four-space indentation.
- Use `// MARK: -` for major sections.
- Prefer explicit `return` in computed properties when the expression is more than a line.
- Keep view builders small and extract private subviews into the same file.
- Use `@ViewBuilder` helpers for conditional content.
- Preview macros at the bottom of each screen file.
