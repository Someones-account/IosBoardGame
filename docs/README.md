# TableTop Hub — Developer Documentation

**TableTop Hub** (Xcode target `IosBoardGame`) is a single-module SwiftUI app for tracking board-game sessions. It maintains a game/rulebook library, a player roster with avatars, match logging and history, tournament brackets, a dice roller, and local import/export. There is no networking and no third-party dependency.

> **Verification status:** this documentation is based on a static review of the current `main` branch. The authoring environment is Linux without Xcode, so the app has not been built or run here. Behaviors described below are derived from source; anything unverified is called out in [ONBOARDING.md](ONBOARDING.md#known-risks).

## Features

| Area | What it does |
|---|---|
| Dashboard | Choose tonight's game, assemble a table, start a logging session, view quick stats and recent matches |
| Logger | Record game, session name, date, duration, notes, players, scores and winners |
| History | Search and filter matches; open details; swipe to edit or delete |
| Match result | Ranked results, winner crowns, date/duration, notes, edit shortcut |
| Rulebooks | Search the game library, add games, edit player counts and house rules |
| Matchmaker | Generate and play through single- or double-elimination brackets, then save a summary match |
| Dice roller | Roll d4–d100, 1–10 dice, with animation and a running total |
| Settings | Active-player profile, CSV export, JSON backup/restore, dark mode, font and text size |
| Player avatars | Optional SF Symbol avatars with initials as fallback; selectable for new players |

## Requirements and build

1. Open `IosBoardGame.xcodeproj` in Xcode.
2. Select the `IosBoardGame` scheme and an iOS simulator or device.
3. Build and run. The target uses an Xcode file-system-synchronized group, so every Swift file under `IosBoardGame/` is compiled automatically.

Project facts from `IosBoardGame.xcodeproj/project.pbxproj`:

| Setting | Value |
|---|---|
| Deployment target | iOS 27.0 |
| Swift language version | 5.0 |
| Device families | iPhone, iPad, vision (`1,2,7`) |
| Bundle identifier | `devplaceholder.$(PROJECT_UNIQUE_VALUE:identifier).$(PRODUCT_NAME:rfc1034identifier)` |
| Targets | One application target; no test target |
| Dependencies | None |

There are no game artwork or app-icon assets in `Assets.xcassets`; the UI therefore uses generated colored fallbacks. Demo data is enabled by `AppEnvironment.useDemoData` and is seeded on first launch.

## Architecture at a glance

```
MyApp
 ├─ AppSettings.shared (UserDefaults) ── preferredColorScheme / DynamicTypeSize / Font
 └─ RootView
     ├─ AppRouter (@StateObject)
     ├─ four tab screens kept mounted, visibility toggled by selected tab
     ├─ overlay ZStack: Settings | Matchmaker | MatchResult
     ├─ safeAreaInset tab bar with center Dice action
     ├─ fullScreenCover: DiceRollerScreen
     └─ sheet: EditMatchSheet

Data layer
 ├─ GameStore.shared    ─┐
 ├─ PlayerStore.shared  ─┼─ RecordStorage → JSON files in Application Support
 ├─ MatchStore.shared   ─┘
 ├─ MatchService          validation / LoggedMatch factory
 └─ AppSettings           UserDefaults preferences
```

The complete layer and navigation description is in [ARCHITECTURE.md](ARCHITECTURE.md).

## Project map

All application sources live in `IosBoardGame/` (approximately 5,250 lines).

| File | Lines | Role |
|---|---:|---|
| `MyApp.swift` | 21 | App entry; applies appearance, text size and font |
| `ContentView.swift` | 17 | Unused Xcode template; not referenced by the app |
| `Backend.swift` | 740 | Models, avatars, settings, storage, stores, backup, CSV, match validation |
| `AppShell.swift` | 391 | Tab/overlay routing, root view, rulebooks screen, tab bar |
| `DashboardScreen.swift` | 616 | Home dashboard |
| `MatchLoggerScreen.swift` | 909 | Logger and view model, edit-match sheet, add-game sheet, theme, avatar components, add-player sheet |
| `MatchHistoryScreen.swift` | 387 | History, search/filter, display helpers on `LoggedMatch` |
| `MatchResultScreen.swift` | 375 | Match result overlay |
| `MatchmakerScreen.swift` | 913 | Bracket models/builder/UI, layout helpers |
| `SettingsScreen.swift` | 417 | Preferences, CSV and JSON backup UI |
| `DiceRollerScreen.swift` | 465 | Dice roller modal |

| Path | Purpose |
|---|---|
| `IosBoardGame.xcodeproj/` | Xcode project (synchronized source group) |
| `IosBoardGame/Assets.xcassets/` | Accent color placeholder; no images |
| `docs/` | This documentation |

## Documentation index

| Document | Contents |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | Layers, startup, routing/overlays, theming, data flows, error handling |
| [DATA_MODEL.md](DATA_MODEL.md) | Domain and persisted models, stores, JSON format, settings, backup/CSV |
| [SCREENS.md](SCREENS.md) | Every screen and sheet: state, dependencies, actions, edge cases |
| [CONVENTIONS.md](CONVENTIONS.md) | Code style, theme tokens, shared components, how to extend the app |
| [ONBOARDING.md](ONBOARDING.md) | Reading order, first-run setup, common tasks, known risks |

## Current constraints

- Persistence is JSON-file based, not SQLite or SwiftData.
- No test target or automated test suite exists.
- Per-game custom statistics are not implemented; the match model stores scores, winners and notes only.
- Player avatars can be chosen when a player is created, but there is no UI for editing an existing player's avatar.
- Game deletion exists in `GameStore` but is not exposed in the UI.
- Tournament brackets are transient and only a summary match is saved.
- There is no localization, deep linking, networking or async data loading apart from the dice animation.

See [ONBOARDING.md](ONBOARDING.md#known-risks) for more detail.
