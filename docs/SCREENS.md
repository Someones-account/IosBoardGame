# Screens

## Screen map

| Screen | File | Presentation | Primary state |
|---|---|---|---|
| Dashboard | `DashboardScreen.swift` | Tab `.home` | Selected game, table players, recent matches |
| Match history | `MatchHistoryScreen.swift` | Tab `.history` | `MatchHistoryViewModel`, filters, delete confirmation |
| Match logger | `MatchLoggerScreen.swift` | Tab `.log` | `MatchLoggerViewModel`, draft consumption |
| Rulebooks | `AppShell.swift` | Tab `.rulebooks` | Search, selected game, add-game sheet |
| Settings | `SettingsScreen.swift` | Overlay `.settings` | `AppSettings`, export documents, status alert |
| Matchmaker | `MatchmakerScreen.swift` | Overlay `.matchmaker` | Tournament type, game, participants, bracket |
| Match result | `MatchResultScreen.swift` | Overlay `.result(match)` | The supplied `LoggedMatch` |
| Dice roller | `DiceRollerScreen.swift` | Full-screen cover | Dice type, count, results, rolling animation |

Shared sheets and components live mainly in `MatchLoggerScreen.swift`; see [CONVENTIONS.md](CONVENTIONS.md#shared-components).

---

## Dashboard

**Purpose:** home screen; choose a game, prepare a table of players, start a logging session and see summary data.

**Dependencies:** `AppRouter`, `GameStore`, `PlayerStore`, `MatchStore`.

**State and behavior**

- `selectedGameID` is initialized to the first game and can be changed through a game menu.
- `joinedPlayerIDs` starts with the first three players; `onAppear` fills it if empty.
- Each table player is shown with `PlayerAvatarGlyph`, name, and an Active/Away state.
  - Tapping a player toggles Active/Away.
  - Long-press context menu removes that player from the table.
- Add-player opens `AddPlayerSheet`; the new player is appended to the table.
- Start Session:
  - Uses active players; if none are active, uses all joined players.
  - Calls `router.startSession(game:players:)`, which stores a `SessionDraft`, selects the Log tab, and clears overlays.
- Stats:
  - Games Played: visible match count.
  - Favorite Game: most frequent game name, or `—`.
  - Top Champion: most frequent winner, or `—`.
- Recent Matches:
  - Three newest matches.
  - Tapping a row opens the result overlay.
  - “See All” switches to History.
- Header:
  - Trophy → Matchmaker.
  - Magnifying glass → History.
  - Gear → Settings.

**Empty state:** “No matches logged yet” card when history is empty.

**Theme:** `DashboardPalette` is a local dynamic palette derived from `Theme`.

---

## Match history

**Purpose:** browse, search and manage all logged matches.

**Dependencies:** `AppRouter`, `MatchHistoryViewModel`, `AppSettings`.

**View model**

`MatchHistoryViewModel` holds the `HistoryFilter`, delete confirmation state and error message. It observes `MatchStore`, `PlayerStore`, `GameStore` and `AppSettings` via Combine so the filtered list refreshes.

**Filtering (`HistoryFilter`)**

- Full-text query over game name, session name and player names.
- Game selection.
- Player membership.
- Relative period: any time, last 7 days, last month, last year.
- Outcome: any result, won, lost.
  - Uses the selected player if one is set; otherwise the active profile from `AppSettings.currentUserID`, falling back to the first player.
- Sorting is newest first.

**Actions**

- Tap a row → `router.openMatchResult(match)`.
- Swipe trailing:
  - Edit → `router.openEditMatch(match)` (sheet).
  - Delete → confirmation dialog, then `MatchStore.delete`.
- “Clear” appears when any filter is active.
- Empty filtered state offers “Clear filters”; empty unfiltered state switches to Log.

**Row content:** game short name tile, game name, date, optional session name, score line, winner badge and duration.

---

## Match logger

**Purpose:** create or edit a match.

**Dependencies:** `AppRouter`, `MatchLoggerViewModel`, stores, `MatchService`.

**Main screen**

- Receives a `SessionDraft` from Dashboard via `.onChange` and `.onAppear`, then clears it.
- Game picker: horizontal chips plus a dashed “add game” button.
- Details card:
  - Session name.
  - Optional date/time via `DateTimeSheet`.
  - Duration in minutes, digits only.
  - Multiline match notes.
- Players card:
  - One row per participant with avatar, name, numeric score, winner toggle, delete button.
  - Add-player opens `AddPlayerSheet`.
  - No participant limit is enforced.
- Log Session:
  - Disabled without a game and at least one participant.
  - Calls `MatchService.makeMatch` then `MatchStore.save`.
  - Shows an alert on success with “View Result”; validation errors show a separate alert.

**Validation rules:** see [ARCHITECTURE.md](ARCHITECTURE.md#logging-a-match).

**Add-player sheet (`AddPlayerSheet`)**

- Shows existing players not already in the match.
- Quick-create row for a new name.
- New players get the next palette color and can choose an optional `PlayerAvatar` from a horizontal strip.
- Duplicate names are rejected with an inline message.
- Picking or creating a player adds them and dismisses the sheet.

**Add-game sheet (`AddGameSheet`)**

- Name, optional short badge text, min/max player steppers.
- Tile color from `GameStore.palette`.
- Optional quick rules summary.
- Calls `GameStore.addGame` and selects the created game.

**Edit-match sheet (`EditMatchSheet`)**

- Opened from History or Match Result via `router.editingMatch`.
- Edits game, session name, date, duration, notes, participant scores and winner flags.
- Can remove participants while more than one remains; it cannot add players.
- Reuses `MatchService.makeMatch(id:...)` and `MatchStore.update`.
- Saves and dismisses. The result overlay, if open underneath, still holds the old value until reopened.

**Supporting sheets:** `DateTimeSheet` uses a graphical `DatePicker`.

---

## Rulebooks

**Purpose:** game library and quick-reference rules.

**Dependencies:** `GameStore`, `AddGameSheet`, `GameRuleDetailSheet`.

**Behavior**

- Search filters by game name or rules summary.
- Rows show badge/short name, game name, min–max players and up to two lines of rules summary.
- Tapping a row opens `GameRuleDetailSheet`.
- Add button opens `AddGameSheet`.
- Detail sheet edits name, short name, min/max players and rules text.
- No delete-game UI exists.

`GameRuleDetailSheet` is private to `AppShell.swift`.

---

## Settings

**Purpose:** profile, data export/import and display preferences.

**Dependencies:** `AppRouter`, `AppSettings`, all three stores.

**Sections**

| Section | Contents |
|---|---|
| Profile | Active player picker; used by History's won/lost filter |
| Library | Opens the Rulebooks tab |
| Export | CSV export of all visible, resolved matches |
| Backup | JSON backup export and restore |
| Display | Dark mode toggle, font menu, text-size menu |
| About | App version from `Bundle`, author label |

**Export/import**

- CSV uses `MatchStore.exportCSV()` and `CSVExportDocument` via `.fileExporter`.
- JSON uses `LibraryBackup` and `JSONBackupDocument`.
- Restore uses `.fileImporter`, security-scoped resource access, replaces games/players and re-saves resolvable matches.
- Failures are shown in a status alert.
- Settings themselves are not backed up.

**Close:** back button calls `router.closeSettings()`.

---

## Match result

**Purpose:** read-only detail for one match, with a shortcut to edit.

**Data:** receives a `LoggedMatch`; no store lookup is performed inside the screen.

**Content**

- Header title: session name if present, otherwise game name, uppercased.
- Back closes the overlay.
- Pencil opens `EditMatchSheet` without dismissing the result.
- Hero artwork:
  - Uses `game.imageName` if a matching asset exists.
  - Otherwise draws a game-colored fallback with a symbol, short name and game banner.
- Results card:
  - Sorted by winner status, then score descending.
  - Rank number, player avatar, name, winner crown, score.
- Stats card: duration (“Not recorded” if nil) and played date.
- Notes card: notes or “No notes were added for this match.”

**Note:** because the overlay receives a value, saving edits in the sheet does not automatically replace the displayed match.

---

## Matchmaker

**Purpose:** generate and play a tournament bracket, then save a summary match.

**Dependencies:** `AppRouter`, `GameStore`, `PlayerStore`, `MatchStore`.

**Setup card**

- Game menu.
- Tournament type menu: Single Elimination, Double Elimination.
- Participants:
  - Initial participants are the first four stored players.
  - Tap a chip to remove it.
  - “Add from library” menu adds an existing player.
  - Text field adds a new name; if the name is new, an avatar picker appears.
  - New names are persisted through `PlayerStore.createPlayer` when possible.
- Changing tournament type regenerates an existing bracket. Adding or removing a participant clears the bracket until it is regenerated.
- Generate is disabled with fewer than two participants.

**Bracket card**

- Single elimination: one horizontal bracket.
- Double elimination: winners bracket, losers bracket and grand final sections.
- Cards are horizontally scrollable; connectors are drawn with `Canvas`.
- Tapping a player in a match advances that player:
  - Winners advance to the next winners match.
  - Losers are routed into the losers bracket in double elimination.
  - Grand-final selection determines the champion.
- Byes are represented as first-round matches with a preset winner.
- Champion banner offers “Save Result,” which writes a summary `LoggedMatch` to history.
- “Tap a player to advance” hint is shown while a bracket exists.

**Limitations**

- Bracket is not persisted; closing the overlay loses it.
- Saving a result does not preserve the bracket tree or per-round results.
- Double-elimination routing uses heuristic formulas and has no automated tests.

---

## Dice roller

**Purpose:** standalone dice tool.

**Presentation:** full-screen cover from the center tab-bar button.

**State**

- Selected die: d4, d6, d8, d10, d12, d20, d100.
- Count: 1–10.
- Current results array.
- Rolling flag and wobble angle.

**Behavior**

- Die-type buttons in two rows.
- Count slider adjusts the number of results; increasing appends new random values, decreasing truncates the list.
- Selecting a new die type rerolls immediately within the new range.
- Tapping the tray or “Roll” runs six quick shuffle ticks with a spring landing.
- Footer shows the formula (`2 + 3 + …`) and total.
- Close button dismisses the modal.

---

## Shared tab bar and shell

`AppTabBar` renders Home, History, center Dice action, Log and Rulebooks. It is injected via `safeAreaInset` in `RootView`, uses dynamic `Theme` colors, and calls `router.go` for tab changes. The center button calls `router.openDiceRoller()`.

The tab bar is also used directly in previews with a static binding.
