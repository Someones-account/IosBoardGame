# Onboarding

## Recommended reading order

1. [README.md](README.md) — feature overview and project map.
2. [ARCHITECTURE.md](ARCHITECTURE.md) — startup, routing, overlays, data flow.
3. [DATA_MODEL.md](DATA_MODEL.md) — models, stores, JSON format, backup/CSV.
4. [SCREENS.md](SCREENS.md) — behavior of each screen.
5. [CONVENTIONS.md](CONVENTIONS.md) — how to change the code safely.

For a first pass through the source, read:

1. `MyApp.swift` → `AppShell.swift` (`AppRouter`, `RootView`, `AppTabBar`).
2. `Backend.swift` (top to bottom: settings, models, stores, `MatchService`).
3. `DashboardScreen.swift` (main entry into logging).
4. `MatchLoggerScreen.swift` (largest screen and home of shared UI components).
5. The remaining screens.

## First run

- Open `IosBoardGame.xcodeproj` in Xcode.
- Select the `IosBoardGame` scheme and an iOS simulator/device.
- Build and run.

On first launch:

- Three games are created: Catan, HoMM, Munchkin.
- Five demo players are created: Alex, Nikita, Maria, Piotr, Ola.
- Five demo matches with notes are created.
- Settings default to light mode, system font and medium text size.
- Data is written to `Application Support/TableTopHub/`.

## Resetting local data

To get back to demo state, delete the app from the simulator/device or remove:

```
Application Support/TableTopHub/games.json
Application Support/TableTopHub/players.json
Application Support/TableTopHub/matches.json
```

The exact container path can be found from Xcode's device container view. Note that deleting only `matches.json` will not regenerate demo matches if `players.json` already exists.

`UserDefaults` preferences are separate. To reset those, delete the app or remove the four `settings.*` keys from the app's defaults.

## Key concepts

### Tabs are always mounted

`RootView` mounts Dashboard, History, Logger and Rulebooks at the same time and toggles opacity/hit testing. Tab state survives switching. `.onAppear` may run for an inactive tab at launch.

### Overlays are a single enum

`AppRouter.overlay` is `.settings`, `.matchmaker`, `.result(match)` or `nil`. Opening a different overlay replaces the current one. Tab changes call `router.go`, which clears the overlay. Edit Match and Dice are separate sheet/full-screen presentations.

### Stores are singletons

Views observe `GameStore.shared`, `PlayerStore.shared` and `MatchStore.shared` directly. View models bridge `objectWillChange` manually when they need to recalculate derived values.

### Matches are stored normalized

Persisted `MatchRecord` stores game/player IDs. `LoggedMatch` is the resolved UI value containing copies of `Game` and `Player`. This distinction matters when changing game/player data.

### Theme is dynamic

`Theme` uses `Color(light:dark:...)`. `MyApp` forces the color scheme from `AppSettings.darkMode`, so each dynamic color resolves at render time.

## Common tasks

### Add a screen

See [CONVENTIONS.md](CONVENTIONS.md#adding-a-new-tab) and [CONVENTIONS.md](CONVENTIONS.md#adding-an-overlay-screen).

### Add a game or player manually

- Games: Rulebooks → `+`.
- Players: Dashboard → `+` next to the table; or during logging, Players → Add player.
- A new player can choose an avatar while being created.

### Change game/player data

- Game: Rulebooks → tap a game → edit fields → Save.
- Player: creation only. There is currently no edit/delete-player UI.

### Reset/reseed demo data

Delete the app or the three JSON files listed above.

### Export data

Settings → Export to CSV, or Settings → Back up library. Restore via Settings → Restore from backup.

### Inspect persisted JSON

Use Xcode's device container browser or simctl:

```sh
xcrun simctl get_app_container booted <bundle-id> data
```

Look under `Library/Application Support/TableTopHub/`.

### Run previews

Most screen files end in `#Preview`. Screens using `AppRouter` need:

```swift
#Preview {
    SomeScreen()
        .environmentObject(AppRouter())
}
```

Store singletons initialize automatically. Previews use in-memory storage only when the view explicitly constructs an injected store; most previews observe `.shared` and therefore use the app environment's file-backed stores in the preview process.

## Known risks

These are current implementation limits, not necessarily bugs reported by users.

### No automated validation

There is no test target and the app was not built in the documentation environment. Changes should be verified in Xcode. The highest-risk untested areas are:

- double-elimination bracket routing;
- backup restore with large/foreign data sets;
- persistence migration across model changes;
- dark-theme contrast in every state.

### JSON persistence has limited migration support

- Files are wrapped in `Envelope { version, items }`, currently version 1.
- A newer version fails the load and is treated as `.failed`.
- Only `Game` has a tolerant custom decoder. Adding a non-optional field to `Player` or `MatchRecord` without a custom decoder can make existing files fail to load.
- Corrupt files are moved to a `.corrupt-<timestamp>.json` backup.

### Resolved matches can become stale in memory

`MatchStore.matches` contains embedded `Game` and `Player` copies. Editing a game through Rulebooks or modifying player data does not update already-loaded matches. Persisted records are ID-based, so the change appears after a reload/relaunch. The Match Result overlay also holds a value; editing through its sheet does not refresh the overlay underneath.

### Orphan matches stay on disk

If a game is deleted or all participants of a match disappear, the `MatchRecord` is kept in the private `orphans` array and re-saved, but it is not visible. Backup restore also preserves old orphans. This is intentional data preservation, but it can surprise with storage/export behavior.

### Backup restore is best-effort

- It is not transactional.
- Settings are not included.
- There is no backup schema version.
- Restoring games/players replaces the stores before matches are resolved, so any imported match that references missing data is skipped.
- An empty games list restores default games instead of an empty library.

### Matchmaker is a structural approximation

- Single elimination with byes is straightforward.
- Double-elimination losers-bracket placement uses formulas/heuristics and has no tests.
- Bracket state is not persisted.
- Saving a tournament writes one summary match with champion score 1 and all others 0; it does not store bracket rounds, per-match results or custom stats.

### Custom per-game statistics are missing

`Game` has min/max players and a rules summary, but no stat-definition table and no per-match custom values. Any game-specific statistic would currently need a new model and persistence change.

### Avatars and artwork

- `PlayerAvatar` is optional and stored as an enum; no image data is stored.
- New players can choose an avatar in Add Player and Matchmaker.
- Existing players cannot change avatars through the UI.
- Game `imageName` references asset names (`catan_box`, etc.), but no such assets exist in `Assets.xcassets`; every game uses generated fallback art.

### UI and project details

- `ContentView.swift` is an unused template.
- The asset catalog contains no AppIcon and only an empty AccentColor set.
- The target requires iOS 27 and uses Swift 5 language mode.
- There is no localization or accessibility audit coverage.
- The tab bar is always present; overlays cover the content area but use their own scroll padding.
- The app is iPhone/iPad/vision-targeted but mostly laid out with fixed sizes; layout on visionOS is not verified.
