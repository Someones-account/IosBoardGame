# Architecture

The app is a single SwiftUI application target with no SPM packages, CocoaPods or networking. Code is organized by file convention into **views**, **routing**, **stores**, **persistence** and a small **business-rules** layer.

## 1. Layers

```
┌──────────────────────────────────────────────────────────────┐
│ App entry — MyApp.swift                                      │
│   AppSettings.shared → color scheme, dynamic type, font      │
│   RootView                                                    │
└────────────────────────────┬─────────────────────────────────┘
                             ▼
┌──────────────────────────────────────────────────────────────┐
│ Views                                                        │
│   Dashboard · MatchHistory · MatchLogger · Rulebooks         │
│   Settings · Matchmaker · MatchResult · DiceRoller           │
│   Sheets: EditMatch · AddPlayer · AddGame · GameRuleDetail   │
└───────────┬──────────────────────────────┬───────────────────┘
            │ observe/read                 │ mutations
            ▼                              ▼
┌──────────────────────────────┐  ┌───────────────────────────┐
│ Routing — AppShell.swift     │  │ Business rules            │
│   AppRouter                   │  │   MatchService.makeMatch  │
│   AppTab, SessionDraft        │  │   store validation        │
└──────────────────────────────┘  └───────────┬───────────────┘
                                              ▼
┌──────────────────────────────────────────────────────────────┐
│ Stores — ObservableObject singletons                         │
│   GameStore.shared · PlayerStore.shared · MatchStore.shared  │
└────────────────────────────┬─────────────────────────────────┘
                             ▼
┌──────────────────────────────────────────────────────────────┐
│ Persistence                                                  │
│   RecordStorage                                              │
│     ├─ FileRecordStorage   → JSON in Application Support     │
│     └─ InMemoryRecordStorage → previews / tests              │
│   Envelope<Item> { version, items }                          │
└──────────────────────────────────────────────────────────────┘
```

`AppSettings` is a separate `ObservableObject` that owns user preferences in `UserDefaults`. Theme colors live in `MatchLoggerScreen.swift`; see §5.

## 2. Startup and dependency injection

`MyApp` creates one `AppSettings` state object and applies it globally:

```swift
@StateObject private var settings = AppSettings.shared

RootView()
    .preferredColorScheme(settings.darkMode ? .dark : .light)
    .dynamicTypeSize(settings.textSize.dynamicTypeSize)
    .environment(\.font, settings.appFont)
    .environmentObject(settings)
```

`RootView` creates the router:

```swift
@StateObject private var router = AppRouter()
```

and injects it with `.environmentObject(router)`. Screens that navigate use:

```swift
@EnvironmentObject private var router: AppRouter
```

Important details:

- `AppSettings` is both a singleton and an `@StateObject` in `MyApp`. Screens generally use `@ObservedObject private var settings = AppSettings.shared` rather than reading it from the environment.
- Stores are **not** environment objects. Screens directly observe the shared instances, for example:
  ```swift
  @ObservedObject private var matchStore = MatchStore.shared
  ```
- Stores accept injected storage/other stores in their initializers for previews and future tests. The default initializer arguments use in-memory storage, while the `.shared` singletons use `AppEnvironment.storage` (`FileRecordStorage`).
- `GameStore`, `PlayerStore` and `MatchStore` are not `@MainActor`-annotated. They are used from the main actor by the UI.

## 3. Navigation model

### Tabs

`AppTab` has four cases: `.home`, `.history`, `.log`, `.rulebooks`. The center Dice button is an action, not a fifth tab.

`RootView` mounts all four tab screens at once and toggles visibility with `page(_:content:)`:

```swift
let isSelected = router.selected == tab
return content()
    .opacity(isSelected ? 1 : 0)
    .allowsHitTesting(isSelected)
    .accessibilityHidden(!isSelected)
```

Consequences:

- Tab state (logger draft, search text, scroll position) survives tab switches because views are not destroyed.
- All tabs are initialized at launch; `.onAppear` on a tab may run even while another tab is visible.

The custom tab bar is supplied through `.safeAreaInset(edge: .bottom)` and binds to a custom `Binding` that calls `router.go(_:)`:

```swift
AppTabBar(
    selection: Binding(
        get: { router.selected },
        set: { router.go($0) }
    )
) {
    router.openDiceRoller()
}
```

This means tapping any tab also clears an active overlay.

### Overlays and sheets

`AppRouter` owns a single overlay state:

```swift
enum Overlay: Equatable {
    case settings
    case matchmaker
    case result(LoggedMatch)
}

@Published private(set) var overlay: Overlay?
```

| State | Presentation | Open | Close |
|---|---|---|---|
| `.settings` | Full-screen `SettingsScreen` in overlay ZStack | `openSettings()` | `closeSettings()` |
| `.matchmaker` | Full-screen `MatchmakerScreen` in overlay ZStack | `openMatchmaker()` | `closeMatchmaker()` |
| `.result(match)` | Full-screen `MatchResultScreen` | `openMatchResult(_:)` | `closeMatchResult()` |
| `editingMatch` | `.sheet(item:)` → `EditMatchSheet` | `openEditMatch(_:)` | Sheet dismiss |
| `showsDiceRoller` | `.fullScreenCover` → `DiceRollerScreen` | `openDiceRoller()` | Dice close button / `dismiss()` |

The tab content ZStack is disabled while an overlay is present:

```swift
.allowsHitTesting(router.overlay == nil)
.accessibilityHidden(router.overlay != nil)
```

The overlay ZStack is always present and switches on `router.overlay`; it animates `.easeOut(duration: 0.2)` on overlay changes. Overlay screens have their own back/close buttons and generally use their own scroll padding.

The tab bar remains outside the overlay and is still visible/interactive. Because its binding calls `router.go(_:)`, switching tabs dismisses the overlay cleanly.

### Session handoff

`SessionDraft` is a transient value representing “start logging this game with these players”:

```swift
struct SessionDraft: Equatable {
    var game: Game
    var players: [Player]
}
```

`Dashboard` calls `router.startSession(game:players:)`, which:

1. stores the draft in `router.sessionDraft`,
2. selects `.log`,
3. clears any overlay.

`MatchLoggerScreen` consumes the draft in both `.onChange(of: router.sessionDraft)` and `.onAppear`, applies it to its view model, then clears `router.sessionDraft`.

## 4. Data flow

### Logging a match

```mermaid
sequenceDiagram
    participant U as User
    participant D as Dashboard
    participant R as AppRouter
    participant L as MatchLogger
    participant S as MatchService
    participant M as MatchStore
    participant F as FileRecordStorage

    U->>D: choose game, toggle players
    U->>D: Start Session
    D->>R: startSession(game, players)
    R->>L: select .log + sessionDraft
    L->>L: applyDraft → participants
    U->>L: details, scores, winners, notes
    U->>L: Log Session
    L->>S: makeMatch(...)
    alt invalid
        S-->>L: MatchValidationError
        L-->>U: alert
    else valid
        S-->>L: LoggedMatch
        L->>M: save(match)
        M->>F: save Envelope<MatchRecord>
        F-->>M: success
        L-->>U: "Session logged" alert
    end
```

`MatchService.makeMatch` enforces:

1. a game is selected;
2. at least one participant exists;
3. player IDs are unique;
4. duration, when provided, is an integer in `1...1440`;
5. the date is not more than five minutes in the future;
6. if no participant is marked as a winner, top scorers are marked automatically;
7. session name and notes are trimmed; empty strings become `nil`.

`MatchStore.save`, `update` and `delete` are optimistic: mutate the published array, persist, and restore the previous array if writing fails.

### History and result

- History filters in memory through `HistoryFilter`: game, player membership, relative period, won/lost (using the filter player or the active profile), then a case-insensitive substring search over game/session/player names.
- Tapping a row calls `router.openMatchResult(match)`.
- Swipe actions open `EditMatchSheet` or show a delete confirmation.
- Result data is a `LoggedMatch` value. The overlay is keyed by `.id(match.id)` so switching between different results rebuilds the view.

### Tournament flow

- `BracketBuilder` generates a `TournamentBracket` from participants and tournament type.
- Bracket state is local `@State` in `MatchmakerScreen` and is lost when the overlay closes.
- Tapping a player in a match calls `TournamentBracket.selectWinner`, which updates winners and advances players.
- When a champion exists, “Save Result” writes one summary `LoggedMatch` to `MatchStore` with champion score `1`, all others `0`, and a session name like `Single Elimination Tournament`.

The double-elimination bracket structure is a structural approximation; see [ONBOARDING.md](ONBOARDING.md#known-risks).

### Settings export/import

- CSV is generated by `MatchStore.exportCSV()` from the resolved matches currently visible to the store (orphan records are excluded).
- JSON backup builds `LibraryBackup` from all three stores and writes it via `JSONBackupDocument`.
- Restore replaces games and players, deletes existing matches, then resolves and saves imported `MatchRecord`s against the newly replaced stores.
- Restore is not transactional and settings are not part of the backup.

## 5. Theming and appearance

`Theme` and `Color(hex:)` live in `MatchLoggerScreen.swift`. This is a cross-file dependency: every screen uses `Theme`.

- Colors are constructed with `Color(light:dark:...)`, backed by a dynamic `UIColor` provider that responds to the effective interface style.
- `MyApp` forces `.preferredColorScheme` from `AppSettings.darkMode`, so the dynamic colors follow the app setting.
- `Theme` includes background, card, accent, ink, muted text, field, stroke, tab bar, badge colors and shadow.
- `DashboardPalette` and `DicePalette` are screen-local palettes that build on `Theme` and add their own dynamic colors.
- `MatchResultScreen` uses a hardcoded dark gradient endpoint in its fallback artwork so the hero retains contrast in both schemes.
- The accent color asset exists only as an empty universal color set; explicit RGB values are used instead.

## 6. Persistence and error handling

The persistence stack is described in detail in [DATA_MODEL.md](DATA_MODEL.md). At the architecture level:

- `RecordStorage` hides file I/O.
- `FileRecordStorage` writes one pretty-printed JSON envelope per collection, ISO-8601 dates, atomic writes.
- Corrupt files are moved aside with a `.corrupt-<timestamp>.json` suffix and the read fails.
- Store load failures are handled differently:
  - `GameStore` falls back to defaults and persists them.
  - `PlayerStore` falls back to demo players only on `.missing`; on failure it loads an empty roster.
  - `MatchStore` loads nothing on failure and preserves unresolved records as orphans.
- Store write failures are generally logged with `print` except for match operations, which roll back and rethrow so the UI can show an alert.

## 7. Cross-file coupling

These are intentional today but worth knowing when moving files:

- `Theme`, `Color(hex:)`, `PlayerAvatarGlyph`, `AvatarPickerStrip`, `FieldBackground`, `AddPlayerSheet`, `AddGameSheet` and `EditMatchSheet` live in `MatchLoggerScreen.swift`.
- `LoggedMatch.winners`, `winnerText` and `scoreLine` are extensions in `MatchHistoryScreen.swift`.
- `RulebooksScreen` lives in `AppShell.swift`.
- `Bracket*` and tournament models live in `MatchmakerScreen.swift`.
- `HistoryFilter` lives in `MatchHistoryScreen.swift`.
- `ContentView.swift` is not used. `MyApp` enters at `RootView`.

## 8. Concurrency and side effects

- The app is effectively single-threaded UI code.
- The dice roller is the only asynchronous animation:
  ```swift
  Task { @MainActor in
      ...
      try? await Task.sleep(nanoseconds: 55_000_000)
  }
  ```
- File I/O is synchronous on the calling thread.
- There is no networking, timers, background refresh or push handling.

## 9. What is not present

No database, no `NavigationStack` at the root, no tests, no localization, no deep links, no dependency-injection container, no custom statistics model, and no asset-based game artwork. The only persistence is JSON plus `UserDefaults`.
