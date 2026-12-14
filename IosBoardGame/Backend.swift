//
//  Backend.swift
//  TableTop Hub
//

import Foundation
import SwiftUI
import Combine

// MARK: - Environment

enum AppEnvironment {
    static let storage: RecordStorage = FileRecordStorage()
    /// ASSUMPTION: seed demo players and matches on first launch only.
    static let useDemoData = true
}

// MARK: - App Settings

enum AppFontChoice: String, CaseIterable, Identifiable, Codable {
    case system = "System"
    case rounded = "Rounded"
    case serif = "Serif"
    case mono = "Mono"

    var id: String { rawValue }

    var design: Font.Design {
        switch self {
        case .system: return .default
        case .rounded: return .rounded
        case .serif: return .serif
        case .mono: return .monospaced
        }
    }
}

enum AppTextSize: String, CaseIterable, Identifiable, Codable {
    case small = "Small"
    case medium = "Medium"
    case large = "Large"

    var id: String { rawValue }

    var dynamicTypeSize: DynamicTypeSize {
        switch self {
        case .small: return .small
        case .medium: return .large
        case .large: return .xLarge
        }
    }
}

final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    @Published var darkMode: Bool {
        didSet { UserDefaults.standard.set(darkMode, forKey: "settings.darkMode") }
    }
    @Published var soundEffectsEnabled: Bool {
        didSet { UserDefaults.standard.set(soundEffectsEnabled, forKey: "settings.soundEffectsEnabled") }
    }
    @Published var fontChoice: AppFontChoice {
        didSet { UserDefaults.standard.set(fontChoice.rawValue, forKey: "settings.fontChoice") }
    }
    @Published var textSize: AppTextSize {
        didSet { UserDefaults.standard.set(textSize.rawValue, forKey: "settings.textSize") }
    }
    @Published var currentUserID: UUID? {
        didSet {
            if let id = currentUserID {
                UserDefaults.standard.set(id.uuidString, forKey: "settings.currentUserID")
            } else {
                UserDefaults.standard.removeObject(forKey: "settings.currentUserID")
            }
        }
    }

    var appFont: Font {
        .system(.body, design: fontChoice.design)
    }

    init() {
        let defaults = UserDefaults.standard
        self.darkMode = defaults.object(forKey: "settings.darkMode") as? Bool ?? false
        self.soundEffectsEnabled = defaults.object(forKey: "settings.soundEffectsEnabled") as? Bool ?? true
        if let rawFont = defaults.string(forKey: "settings.fontChoice"),
           let parsedFont = AppFontChoice(rawValue: rawFont) {
            self.fontChoice = parsedFont
        } else {
            self.fontChoice = .system
        }
        if let rawSize = defaults.string(forKey: "settings.textSize"),
           let parsedSize = AppTextSize(rawValue: rawSize) {
            self.textSize = parsedSize
        } else {
            self.textSize = .medium
        }
        if let rawID = defaults.string(forKey: "settings.currentUserID"),
           let parsedID = UUID(uuidString: rawID) {
            self.currentUserID = parsedID
        } else {
            self.currentUserID = PlayerStore.demoPlayers.first?.id
        }
    }
}

// MARK: - Domain models

struct Game: Identifiable, Hashable, Codable {
    var id: UUID = UUID()
    var name: String
    var shortName: String       // text inside the circle (max 5 characters)
    var colorHex: UInt32
    var imageName: String? = nil // asset-catalog hero artwork, if available
    var minPlayers: Int = 2
    var maxPlayers: Int = 6
    var rulesSummary: String = ""

    var color: Color { Color(hex: colorHex) }

    init(id: UUID = UUID(),
         name: String,
         shortName: String,
         colorHex: UInt32,
         imageName: String? = nil,
         minPlayers: Int = 2,
         maxPlayers: Int = 6,
         rulesSummary: String = "") {
        self.id = id
        self.name = name
        self.shortName = shortName
        self.colorHex = colorHex
        self.imageName = imageName
        self.minPlayers = minPlayers
        self.maxPlayers = maxPlayers
        self.rulesSummary = rulesSummary
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, shortName, colorHex, imageName, minPlayers, maxPlayers, rulesSummary
    }

    /// Decodes older saved games that predate the player-count and rules fields.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try container.decode(String.self, forKey: .name)
        shortName = try container.decode(String.self, forKey: .shortName)
        colorHex = try container.decode(UInt32.self, forKey: .colorHex)
        imageName = try container.decodeIfPresent(String.self, forKey: .imageName)
        minPlayers = try container.decodeIfPresent(Int.self, forKey: .minPlayers) ?? 2
        maxPlayers = try container.decodeIfPresent(Int.self, forKey: .maxPlayers) ?? 6
        rulesSummary = try container.decodeIfPresent(String.self, forKey: .rulesSummary) ?? ""
    }
}

enum PlayerAvatar: String, CaseIterable, Codable, Identifiable, Hashable {
    case crown, shield, flame, dice, bolt, star, hare, tortoise, paw, leaf

    var id: String { rawValue }

    var label: String {
        switch self {
        case .crown: return "Crown"
        case .shield: return "Shield"
        case .flame: return "Flame"
        case .dice: return "Dice"
        case .bolt: return "Bolt"
        case .star: return "Star"
        case .hare: return "Hare"
        case .tortoise: return "Tortoise"
        case .paw: return "Paw"
        case .leaf: return "Leaf"
        }
    }

    var symbolName: String {
        switch self {
        case .crown: return "crown.fill"
        case .shield: return "shield.fill"
        case .flame: return "flame.fill"
        case .dice: return "die.face.5.fill"
        case .bolt: return "bolt.fill"
        case .star: return "star.fill"
        case .hare: return "hare.fill"
        case .tortoise: return "tortoise.fill"
        case .paw: return "pawprint.fill"
        case .leaf: return "leaf.fill"
        }
    }
}

struct Player: Identifiable, Hashable, Codable {
    var id: UUID = UUID()
    var name: String
    var colorIndex: Int
    var avatar: PlayerAvatar? = nil

    var initial: String { String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased() }
    var color: Color { Theme.avatarPalette[abs(colorIndex) % Theme.avatarPalette.count] }
}

/// A player taking part in the match being logged.
struct Participant: Identifiable, Hashable, Codable {
    var id: UUID = UUID()
    var player: Player
    var score: Int?
    var isWinner: Bool = false
}

/// A match with its game and players already resolved (what the UI works with).
struct LoggedMatch: Identifiable, Hashable {
    var id: UUID = UUID()
    var game: Game
    var sessionName: String?
    var date: Date
    var durationMinutes: Int?
    var participants: [Participant]
    var notes: String? = nil
}

// MARK: - Persisted records (normalized: only IDs, no copies)

struct ParticipantRecord: Codable {
    var playerID: UUID
    var score: Int?
    var isWinner: Bool
}

struct MatchRecord: Codable, Identifiable {
    var id: UUID
    var gameID: UUID
    var sessionName: String?
    var date: Date
    var durationMinutes: Int?
    var results: [ParticipantRecord]
    var notes: String?

    init(_ m: LoggedMatch) {
        id = m.id
        gameID = m.game.id
        sessionName = m.sessionName
        date = m.date
        durationMinutes = m.durationMinutes
        results = m.participants.map { ParticipantRecord(playerID: $0.player.id, score: $0.score, isWinner: $0.isWinner) }
        notes = m.notes
    }

    /// nil if the game or all players no longer exist.
    func resolved(games: [UUID: Game], players: [UUID: Player]) -> LoggedMatch? {
        guard let game = games[gameID] else { return nil }
        let participants = results.compactMap { r in
            players[r.playerID].map { Participant(player: $0, score: r.score, isWinner: r.isWinner) }
        }
        guard !participants.isEmpty else { return nil }
        return LoggedMatch(id: id, game: game, sessionName: sessionName, date: date,
                           durationMinutes: durationMinutes, participants: participants,
                           notes: notes)
    }
}

// MARK: - Errors

enum LibraryError: LocalizedError, Equatable {
    case emptyName
    case duplicateName(String)

    var errorDescription: String? {
        switch self {
        case .emptyName: return "Please enter a name."
        case .duplicateName(let n): return "“\(n)” already exists."
        }
    }
}

enum MatchValidationError: LocalizedError, Equatable {
    case noGame, noPlayers, duplicatePlayer(String), invalidDuration, dateInFuture

    var errorDescription: String? {
        switch self {
        case .noGame: return "Choose a game first."
        case .noPlayers: return "Add at least one player."
        case .duplicatePlayer(let n): return "\(n) is added more than once."
        case .invalidDuration: return "Duration must be between 1 and 1440 minutes."
        case .dateInFuture: return "The date can't be in the future."
        }
    }
}

enum StorageError: LocalizedError {
    case newerSchema(Int)
    var errorDescription: String? { "The saved data was written by a newer version of the app." }
}

// MARK: - Persistence

protocol RecordStorage {
    func load<T: Decodable>(_ type: T.Type, name: String) throws -> T?
    func save<T: Encodable>(_ value: T, name: String) throws
}

enum JSONCoding {
    static func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }
    static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}

/// One JSON file per collection in Application Support/TableTopHub.
struct FileRecordStorage: RecordStorage {
    let directory: URL

    init(directory: URL? = nil) {
        if let directory {
            self.directory = directory
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            self.directory = base.appendingPathComponent("TableTopHub", isDirectory: true)
        }
    }

    private func url(_ name: String) -> URL { directory.appendingPathComponent(name + ".json") }

    func load<T: Decodable>(_ type: T.Type, name: String) throws -> T? {
        let fileURL = url(name)
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        let data = try Data(contentsOf: fileURL)
        do {
            return try JSONCoding.decoder().decode(T.self, from: data)
        } catch {
            let backup = directory.appendingPathComponent("\(name).corrupt-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: fileURL, to: backup)
            throw error
        }
    }

    func save<T: Encodable>(_ value: T, name: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONCoding.encoder().encode(value).write(to: url(name), options: [.atomic])
    }
}

/// For previews and tests.
final class InMemoryRecordStorage: RecordStorage {
    private var blobs: [String: Data] = [:]

    func load<T: Decodable>(_ type: T.Type, name: String) throws -> T? {
        guard let data = blobs[name] else { return nil }
        return try JSONCoding.decoder().decode(T.self, from: data)
    }
    func save<T: Encodable>(_ value: T, name: String) throws {
        blobs[name] = try JSONCoding.encoder().encode(value)
    }
}

private enum Schema { static let version = 1 }

private struct Envelope<Item: Codable>: Codable {
    var version: Int
    var items: [Item]
}

enum LoadResult<Item> {
    case missing
    case loaded([Item])
    case failed
}

extension RecordStorage {
    func loadItems<Item: Codable>(_ type: Item.Type, name: String) -> LoadResult<Item> {
        do {
            guard let envelope = try load(Envelope<Item>.self, name: name) else { return .missing }
            guard envelope.version <= Schema.version else { throw StorageError.newerSchema(envelope.version) }
            return .loaded(envelope.items)
        } catch {
            print("[Storage] could not read \(name): \(error)")
            return .failed
        }
    }

    func saveItems<Item: Codable>(_ items: [Item], name: String) throws {
        try save(Envelope(version: Schema.version, items: items), name: name)
    }
}

// MARK: - GameStore

final class GameStore: ObservableObject {
    static let shared = GameStore(storage: AppEnvironment.storage)

    static let palette: [UInt32] = [0x4E7A63, 0x5C7FA3, 0xC98B4A, 0xB4647A, 0x8E6BB0, 0x6B8F71]

    static let defaults: [Game] = [
        Game(
            id: UUID(uuidString: "6F1A0001-0000-4000-8000-000000000001")!,
            name: "Catan",
            shortName: "Catan",
            colorHex: 0x4E7A63,
            imageName: "catan_box",
            minPlayers: 3,
            maxPlayers: 4,
            rulesSummary: "Collect and trade Brick, Lumber, Wool, Grain, and Ore to build roads, settlements, and cities. First player to reach 10 Victory Points on their turn wins."
        ),
        Game(
            id: UUID(uuidString: "6F1A0001-0000-4000-8000-000000000002")!,
            name: "HoMM",
            shortName: "HoMM",
            colorHex: 0x5C7FA3,
            imageName: "homm_box",
            minPlayers: 2,
            maxPlayers: 4,
            rulesSummary: "Explore tiles, flag mines, recruit fantasy armies, and level up your Hero. Capture enemy towns or fulfill the scenario objective to claim victory."
        ),
        Game(
            id: UUID(uuidString: "6F1A0001-0000-4000-8000-000000000003")!,
            name: "Munchkin",
            shortName: "Munch",
            colorHex: 0xC98B4A,
            imageName: "munchkin_box",
            minPlayers: 3,
            maxPlayers: 6,
            rulesSummary: "Kick open dungeon doors, fight monsters, equip ridiculous gear, and backstab friends. First player to reach Level 10 by defeating a monster wins."
        )
    ]

    @Published private(set) var games: [Game] = []
    private let storage: RecordStorage

    init(storage: RecordStorage = InMemoryRecordStorage()) {
        self.storage = storage
        switch storage.loadItems(Game.self, name: "games") {
        case .loaded(let items) where !items.isEmpty:
            games = items
        default:
            games = Self.defaults
            persist()
        }
    }

    func game(id: UUID) -> Game? { games.first { $0.id == id } }

    @discardableResult
    func addGame(name: String,
                 shortName: String = "",
                 colorHex: UInt32? = nil,
                 minPlayers: Int = 2,
                 maxPlayers: Int = 6,
                 rulesSummary: String = "") throws -> Game {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LibraryError.emptyName }
        guard !games.contains(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            throw LibraryError.duplicateName(trimmed)
        }
        var short = shortName.trimmingCharacters(in: .whitespaces)
        if short.isEmpty { short = trimmed }
        short = String(short.filter { !$0.isWhitespace }.prefix(5))

        let game = Game(
            name: trimmed,
            shortName: short,
            colorHex: colorHex ?? Self.palette[games.count % Self.palette.count],
            minPlayers: min(minPlayers, maxPlayers),
            maxPlayers: max(minPlayers, maxPlayers),
            rulesSummary: rulesSummary.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        games.append(game)
        persist()
        return game
    }

    func updateGame(_ updated: Game) throws {
        let trimmed = updated.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LibraryError.emptyName }
        guard !games.contains(where: { $0.id != updated.id && $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            throw LibraryError.duplicateName(trimmed)
        }
        guard let idx = games.firstIndex(where: { $0.id == updated.id }) else { return }
        var copy = updated
        copy.name = trimmed
        var short = copy.shortName.trimmingCharacters(in: .whitespaces)
        if short.isEmpty { short = trimmed }
        copy.shortName = String(short.filter { !$0.isWhitespace }.prefix(5))
        games[idx] = copy
        persist()
    }

    func deleteGame(id: UUID) {
        games.removeAll { $0.id == id }
        persist()
    }

    func replaceAll(_ newGames: [Game]) {
        games = newGames.isEmpty ? Self.defaults : newGames
        persist()
    }

    private func persist() {
        do { try storage.saveItems(games, name: "games") }
        catch { print("[GameStore] save failed: \(error)") }
    }
}

// MARK: - PlayerStore

final class PlayerStore: ObservableObject {
    static let shared = PlayerStore(storage: AppEnvironment.storage)

    static let demoPlayers: [Player] = [
        Player(id: UUID(uuidString: "7A1B0001-0000-4000-8000-000000000001")!, name: "Alex", colorIndex: 0),
        Player(id: UUID(uuidString: "7A1B0001-0000-4000-8000-000000000002")!, name: "Nikita", colorIndex: 1),
        Player(id: UUID(uuidString: "7A1B0001-0000-4000-8000-000000000003")!, name: "Maria", colorIndex: 2),
        Player(id: UUID(uuidString: "7A1B0001-0000-4000-8000-000000000004")!, name: "Piotr", colorIndex: 3),
        Player(id: UUID(uuidString: "7A1B0001-0000-4000-8000-000000000005")!, name: "Ola", colorIndex: 4)
    ]

    @Published private(set) var players: [Player] = []
    private(set) var seededDemoData = false
    private let storage: RecordStorage

    init(storage: RecordStorage = InMemoryRecordStorage()) {
        self.storage = storage
        switch storage.loadItems(Player.self, name: "players") {
        case .loaded(let items):
            players = items
        case .missing:
            if AppEnvironment.useDemoData {
                players = Self.demoPlayers
                seededDemoData = true
            }
            persist()
        case .failed:
            players = []
        }
    }

    func player(id: UUID) -> Player? { players.first { $0.id == id } }

    func exists(name: String) -> Bool {
        let n = name.trimmingCharacters(in: .whitespaces)
        return players.contains { $0.name.caseInsensitiveCompare(n) == .orderedSame }
    }

    @discardableResult
    func createPlayer(name: String, avatar: PlayerAvatar? = nil) throws -> Player {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LibraryError.emptyName }
        guard !exists(name: trimmed) else { throw LibraryError.duplicateName(trimmed) }
        let player = Player(name: trimmed, colorIndex: players.count, avatar: avatar)
        players.append(player)
        persist()
        return player
    }

    func replaceAll(_ newPlayers: [Player]) {
        players = newPlayers
        persist()
    }

    private func persist() {
        do { try storage.saveItems(players, name: "players") }
        catch { print("[PlayerStore] save failed: \(error)") }
    }
}

// MARK: - MatchStore

final class MatchStore: ObservableObject {
    static let shared = MatchStore(storage: AppEnvironment.storage,
                                   gameStore: .shared, playerStore: .shared)

    @Published private(set) var matches: [LoggedMatch] = []

    private let storage: RecordStorage
    private var orphans: [MatchRecord] = []

    init(storage: RecordStorage = InMemoryRecordStorage(),
         gameStore: GameStore = GameStore(),
         playerStore: PlayerStore = PlayerStore()) {
        self.storage = storage
        switch storage.loadItems(MatchRecord.self, name: "matches") {
        case .loaded(let records):
            let games = Dictionary(uniqueKeysWithValues: gameStore.games.map { ($0.id, $0) })
            let players = Dictionary(uniqueKeysWithValues: playerStore.players.map { ($0.id, $0) })
            for record in records {
                if let match = record.resolved(games: games, players: players) {
                    matches.append(match)
                } else {
                    orphans.append(record)
                }
            }
        case .missing:
            if AppEnvironment.useDemoData && playerStore.seededDemoData {
                matches = Self.demoMatches(games: gameStore.games, players: playerStore.players)
                try? persist()
            }
        case .failed:
            break
        }
    }

    func save(_ match: LoggedMatch) throws {
        let previous = matches
        matches.insert(match, at: 0)
        do { try persist() } catch { matches = previous; throw error }
    }

    func update(_ match: LoggedMatch) throws {
        guard let index = matches.firstIndex(where: { $0.id == match.id }) else { return }
        let previous = matches
        matches[index] = match
        do { try persist() } catch { matches = previous; throw error }
    }

    func delete(id: UUID) throws {
        let previous = matches
        matches.removeAll { $0.id == id }
        do { try persist() } catch { matches = previous; throw error }
    }

    func exportCSV() -> String {
        var rows = ["Date,Game,Session,DurationMinutes,Winners,ParticipantsAndScores,Notes"]
        let formatter = ISO8601DateFormatter()
        for m in matches.sorted(by: { $0.date > $1.date }) {
            let dateStr = formatter.string(from: m.date)
            let gameStr = csvEscape(m.game.name)
            let sessionStr = csvEscape(m.sessionName ?? "")
            let durationStr = m.durationMinutes.map(String.init) ?? ""
            let winnersStr = csvEscape(m.winners.map(\.player.name).joined(separator: "; "))
            let scoresStr = csvEscape(m.participants.map { "\($0.player.name): \($0.score.map(String.init) ?? "-")" }.joined(separator: "; "))
            let notesStr = csvEscape(m.notes ?? "")
            rows.append("\(dateStr),\(gameStr),\(sessionStr),\(durationStr),\(winnersStr),\(scoresStr),\(notesStr)")
        }
        return rows.joined(separator: "\n")
    }

    private func csvEscape(_ text: String) -> String {
        let escaped = text.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }

    private func persist() throws {
        try storage.saveItems(matches.map(MatchRecord.init) + orphans, name: "matches")
    }

    private static func demoMatches(games g: [Game], players p: [Player]) -> [LoggedMatch] {
        guard g.count >= 3, p.count >= 5 else { return [] }
        func ago(_ days: Int) -> Date { Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date() }
        func match(_ game: Game, _ name: String?, _ days: Int, _ mins: Int,
                   _ results: [(Player, Int, Bool)], notes: String? = nil) -> LoggedMatch {
            LoggedMatch(game: game, sessionName: name, date: ago(days), durationMinutes: mins,
                        participants: results.map { Participant(player: $0.0, score: $0.1, isWinner: $0.2) },
                        notes: notes)
        }
        return [
            match(g[0], "Friday night", 2, 78, [(p[0], 12, true), (p[1], 8, false), (p[2], 5, false)],
                  notes: "The longest road changed hands twice in the final turn. Alex sealed the win with a sheep-for-ore trade nobody saw coming."),
            match(g[2], nil, 6, 45, [(p[1], 9, true), (p[0], 7, false), (p[3], 4, false)],
                  notes: "A quick lunch break session. Nikita was one level away from victory when the hour ran out."),
            match(g[1], "Hot seat", 13, 120, [(p[2], 3, true), (p[0], 2, false)],
                  notes: "Griffins carried the day. Maria never lost a single hero, which is a first for this table."),
            match(g[0], nil, 24, 85, [(p[4], 11, true), (p[0], 10, false), (p[2], 6, false)],
                  notes: "The closest finish we have had. One road, one wheat, and a very lucky roll decided it."),
            match(g[2], "Office lunch", 60, 50, [(p[3], 10, true), (p[4], 8, false), (p[1], 8, false)],
                  notes: "Piotr leaned into every trick card he owned. Nobody at the table has forgiven him yet.")
        ]
    }
}

// MARK: - Backup Snapshot

struct LibraryBackup: Codable {
    var exportedAt: Date
    var games: [Game]
    var players: [Player]
    var matches: [MatchRecord]
}

// MARK: - MatchService (business rules)

enum MatchService {
    static let durationRange = 1...1440
    static let autoPickWinners = true

    static func makeMatch(id: UUID = UUID(),
                          game: Game?,
                          sessionName: String,
                          date: Date?,
                          durationText: String,
                          participants: [Participant],
                          notes: String? = nil,
                          now: Date = Date()) throws -> LoggedMatch {
        guard let game else { throw MatchValidationError.noGame }
        guard !participants.isEmpty else { throw MatchValidationError.noPlayers }

        var seen = Set<UUID>()
        for p in participants where !seen.insert(p.player.id).inserted {
            throw MatchValidationError.duplicatePlayer(p.player.name)
        }

        var minutes: Int?
        let durationInput = durationText.trimmingCharacters(in: .whitespaces)
        if !durationInput.isEmpty {
            guard let value = Int(durationInput), durationRange.contains(value) else {
                throw MatchValidationError.invalidDuration
            }
            minutes = value
        }

        let when = date ?? now
        guard when <= now.addingTimeInterval(300) else { throw MatchValidationError.dateInFuture }

        var finalParticipants = participants
        if autoPickWinners && !participants.contains(where: \.isWinner) {
            finalParticipants = withHighestScoreAsWinners(participants)
        }

        let name = sessionName.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNotes = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        return LoggedMatch(id: id,
                           game: game,
                           sessionName: name.isEmpty ? nil : name,
                           date: when,
                           durationMinutes: minutes,
                           participants: finalParticipants,
                           notes: (cleanNotes?.isEmpty ?? true) ? nil : cleanNotes)
    }

    static func withHighestScoreAsWinners(_ participants: [Participant]) -> [Participant] {
        guard let top = participants.compactMap(\.score).max() else { return participants }
        return participants.map { p in
            var copy = p
            copy.isWinner = (p.score == top)
            return copy
        }
    }
}
