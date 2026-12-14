//
//  MatchLoggerScreen.swift
//  TableTop Hub
//

import SwiftUI
import Combine
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Theme

enum Theme {
    static let background = Color(light: 0xFBF8F3, dark: 0x161210)
    static let card       = Color(light: 0xFFFFFF, dark: 0x221C19)
    static let accent     = Color(light: 0xBF5238, dark: 0xCF5E43)
    static let ink        = Color(light: 0x2A1B14, dark: 0xF5EDE6)
    static let muted      = Color(light: 0x7A6B62, dark: 0xA8988E)
    static let field      = Color(light: 0xF4F1EC, dark: 0x2D2521)
    static let stroke     = Color(light: 0xE6DDD2, dark: 0x3A302B)
    static let tabBar     = Color(light: 0xFFFDFA, dark: 0x1E1815)
    static let badgeBg    = Color(light: 0xF9E6DF, dark: 0x3D231C)
    static let badgeText  = Color(light: 0x9E3F28, dark: 0xF09B82)
    static let shadow     = Color(light: 0x4F2E1A, dark: 0x000000, lightAlpha: 0.09, darkAlpha: 0.38)

    static let avatarPalette: [Color] = [
        Color(hex: 0xC8553D), Color(hex: 0x8A9A5B), Color(hex: 0x4F8A9C),
        Color(hex: 0xB4647A), Color(hex: 0xC98B4A), Color(hex: 0x5C7FA3),
        Color(hex: 0x6B8F71), Color(hex: 0x8E6BB0)
    ]
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }

    init(light: UInt32, dark: UInt32, lightAlpha: Double = 1, darkAlpha: Double = 1) {
        #if canImport(UIKit)
        self.init(uiColor: UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let hex = isDark ? dark : light
            let alpha = isDark ? darkAlpha : lightAlpha
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: alpha
            )
        })
        #else
        self.init(hex: light, alpha: lightAlpha)
        #endif
    }
}

// MARK: - View model

final class MatchLoggerViewModel: ObservableObject {
    let gameStore: GameStore
    let playerStore: PlayerStore
    let matchStore: MatchStore

    @Published var selectedGameID: UUID?
    @Published var sessionName = ""
    @Published var date: Date?
    @Published var durationText = ""
    @Published var notes = ""
    @Published var participants: [Participant] = []
    @Published var lastLogged: LoggedMatch?
    @Published var errorMessage: String?

    private var cancellables = Set<AnyCancellable>()

    init(gameStore: GameStore = .shared,
         playerStore: PlayerStore = .shared,
         matchStore: MatchStore = .shared) {
        self.gameStore = gameStore
        self.playerStore = playerStore
        self.matchStore = matchStore

        gameStore.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
        playerStore.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)

        selectedGameID = gameStore.games.first?.id
    }

    var games: [Game] { gameStore.games }
    var selectedGame: Game? { games.first { $0.id == selectedGameID } }
    var canLog: Bool { selectedGame != nil && !participants.isEmpty }
    var addedPlayerIDs: Set<UUID> { Set(participants.map { $0.player.id }) }

    func applyDraft(_ draft: SessionDraft) {
        selectedGameID = draft.game.id
        participants = draft.players.map { Participant(player: $0) }
        sessionName = ""
        date = nil
        durationText = ""
        notes = ""
    }

    func add(_ player: Player) {
        guard !addedPlayerIDs.contains(player.id) else { return }
        withAnimation { participants.append(Participant(player: player)) }
    }

    func remove(_ id: UUID) {
        withAnimation { participants.removeAll { $0.id == id } }
    }

    func log() {
        print(selectedGame?.imageName ?? "nil")
        do {
            let match = try MatchService.makeMatch(
                game: selectedGame,
                sessionName: sessionName,
                date: date,
                durationText: durationText,
                participants: participants,
                notes: notes
            )
            try matchStore.save(match)
            lastLogged = match
            reset()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func reset() {
        selectedGameID = gameStore.games.first?.id
        sessionName = ""
        date = nil
        durationText = ""
        notes = ""
        participants = []
    }
}

// MARK: - Screen

struct MatchLoggerScreen: View {
    @EnvironmentObject private var router: AppRouter
    @StateObject private var vm = MatchLoggerViewModel()
    @State private var showAddPlayer = false
    @State private var showAddGameSheet = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Match logger")
                    .font(.system(size: 32, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 8)
                    .accessibilityAddTraits(.isHeader)

                GamePickerCard(games: vm.games,
                               selectedID: $vm.selectedGameID,
                               onAddGame: { showAddGameSheet = true })

                DetailsCard(sessionName: $vm.sessionName,
                            date: $vm.date,
                            duration: $vm.durationText,
                            notes: $vm.notes)

                PlayersCard(participants: $vm.participants,
                            onDelete: vm.remove,
                            onAdd: { showAddPlayer = true })

                LogSessionButton(isEnabled: vm.canLog, action: vm.log)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 104)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Theme.background.ignoresSafeArea())
        .onChange(of: router.sessionDraft) { _, draft in
            guard let draft else { return }
            vm.applyDraft(draft)
            router.sessionDraft = nil
        }
        .onAppear {
            if let draft = router.sessionDraft {
                vm.applyDraft(draft)
                router.sessionDraft = nil
            }
        }
        .sheet(isPresented: $showAddPlayer) {
            AddPlayerSheet(store: vm.playerStore,
                           alreadyAdded: vm.addedPlayerIDs,
                           onPick: vm.add)
        }
        .sheet(isPresented: $showAddGameSheet) {
            AddGameSheet(store: vm.gameStore) { created in
                vm.selectedGameID = created.id
            }
        }
        .alert("Couldn't log session",
               isPresented: Binding(get: { vm.errorMessage != nil },
                                    set: { if !$0 { vm.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(vm.errorMessage ?? "")
        }
        .alert("Session logged",
               isPresented: Binding(get: { vm.lastLogged != nil },
                                    set: { if !$0 { vm.lastLogged = nil } })) {
            Button("View Result") {
                if let m = vm.lastLogged {
                    vm.lastLogged = nil
                    router.openMatchResult(m)
                }
            }
            Button("OK", role: .cancel) {}
        } message: {
            if let m = vm.lastLogged {
                Text("\(m.game.name) with \(m.participants.count) player(s) was saved.")
            }
        }
    }
}

struct GameArtworkView: View {
    let game: Game
    var cornerRadius: CGFloat = 12
    var isCircle: Bool = false

    private var assetImage: Image? {
        #if canImport(UIKit)
        guard let name = game.imageName, !name.isEmpty, UIImage(named: name) != nil else {
            return nil
        }
        return Image(name)
        #else
        return nil
        #endif
    }

    var body: some View {
        Group {
            if let assetImage {
                assetImage
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    game.color
                    Text(game.shortName)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                        .padding(4)
                }
            }
        }
        .clipShape(shape)
        .overlay(
            shape.stroke(Theme.ink.opacity(0.08), lineWidth: 1)
        )
    }

    private var shape: AnyShape {
        if isCircle {
            AnyShape(Circle())
        } else {
            AnyShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}

// MARK: - Edit Match Sheet

struct EditMatchSheet: View {
    let match: LoggedMatch
    @ObservedObject private var gameStore = GameStore.shared
    @ObservedObject private var matchStore = MatchStore.shared
    @Environment(\.dismiss) private var dismiss

    @State private var selectedGameID: UUID = UUID()
    @State private var sessionName: String = ""
    @State private var date: Date = Date()
    @State private var durationText: String = ""
    @State private var notes: String = ""
    @State private var participants: [Participant] = []
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    GamePickerCard(games: gameStore.games,
                                   selectedID: Binding(
                                       get: { selectedGameID },
                                       set: { if let id = $0 { selectedGameID = id } }
                                   ),
                                   onAddGame: {})

                    Card {
                        VStack(spacing: 10) {
                            TextField("Session name (optional)", text: $sessionName)
                                .font(.system(size: 17))
                                .modifier(FieldBackground())

                            DatePicker("Played", selection: $date)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 48)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.field))

                            TextField("Duration (minutes)", text: $durationText)
                                .font(.system(size: 17))
                                .keyboardType(.numberPad)
                                .modifier(FieldBackground())

                            TextField("Notes (optional)", text: $notes, axis: .vertical)
                                .lineLimit(2...4)
                                .font(.system(size: 16))
                                .padding(.vertical, 10)
                                .modifier(FieldBackground())
                        }
                    }

                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            CardCaption(text: "Players & Scores")
                            ForEach($participants) { $participant in
                                PlayerRow(participant: $participant) {
                                    if participants.count > 1 {
                                        participants.removeAll { $0.id == participant.id }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(18)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Edit Match")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveChanges() }
                }
            }
            .onAppear {
                selectedGameID = match.game.id
                sessionName = match.sessionName ?? ""
                date = match.date
                durationText = match.durationMinutes.map(String.init) ?? ""
                notes = match.notes ?? ""
                participants = match.participants
            }
            .alert("Couldn't update match",
                   isPresented: Binding(get: { errorMessage != nil },
                                        set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func saveChanges() {
        do {
            let updated = try MatchService.makeMatch(
                id: match.id,
                game: gameStore.game(id: selectedGameID),
                sessionName: sessionName,
                date: date,
                durationText: durationText,
                participants: participants,
                notes: notes
            )
            try matchStore.update(updated)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Add Game Sheet

struct AddGameSheet: View {
    @ObservedObject var store: GameStore
    let onCreated: (Game) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var shortName = ""
    @State private var selectedColorHex: UInt32 = GameStore.palette[0]
    @State private var minPlayers = 2
    @State private var maxPlayers = 4
    @State private var rulesSummary = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Game Details") {
                    TextField("Game name (e.g. Terraforming Mars)", text: $name)
                        .textInputAutocapitalization(.words)
                    TextField("Badge text (max 5 chars, optional)", text: $shortName)
                    Stepper("Min players: \(minPlayers)", value: $minPlayers, in: 1...12)
                    Stepper("Max players: \(maxPlayers)", value: $maxPlayers, in: minPlayers...20)
                }

                Section("Tile Color") {
                    HStack(spacing: 14) {
                        ForEach(GameStore.palette, id: \.self) { hex in
                            Button {
                                selectedColorHex = hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 34, height: 34)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Theme.ink, lineWidth: selectedColorHex == hex ? 3 : 0)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Quick Rules Summary (optional)") {
                    TextEditor(text: $rulesSummary)
                        .frame(minHeight: 90)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
            .navigationTitle("Add Game")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        do {
                            let created = try store.addGame(
                                name: name,
                                shortName: shortName,
                                colorHex: selectedColorHex,
                                minPlayers: minPlayers,
                                maxPlayers: maxPlayers,
                                rulesSummary: rulesSummary
                            )
                            onCreated(created)
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

// MARK: - Cards

private struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.card))
            .shadow(color: Theme.shadow, radius: 14, y: 6)
    }
}

private struct CardCaption: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 12, weight: .semibold))
            .tracking(1.4)
            .foregroundStyle(Theme.muted)
    }
}

struct FieldBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 14)
            .frame(minHeight: 48)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.field))
    }
}

// MARK: Game picker

private struct GamePickerCard: View {
    let games: [Game]
    @Binding var selectedID: UUID?
    let onAddGame: () -> Void

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardCaption(text: "Choose a game")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 16) {
                        ForEach(games) { game in
                            Button { selectedID = game.id } label: {
                                GameChip(game: game, isSelected: game.id == selectedID)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(game.name)
                            .accessibilityAddTraits(game.id == selectedID ? .isSelected : [])
                        }
                        Button(action: onAddGame) {
                            Image(systemName: "plus")
                                .font(.system(size: 20, weight: .medium))
                                .foregroundStyle(Theme.accent)
                                .frame(width: 52, height: 52)
                                .overlay(Circle().strokeBorder(Theme.stroke, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                                .frame(minWidth: 52, minHeight: 66, alignment: .top)
                        }
                        .accessibilityLabel("Add game")
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}

private struct GameChip: View {
    let game: Game
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 6) {
            GameArtworkView(game: game, isCircle: true)
                .frame(width: 52, height: 52)
                .padding(3)
                .overlay(Circle().strokeBorder(isSelected ? Theme.accent : .clear, lineWidth: 2))

            Text(game.name)
                .font(.system(size: 11))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
        }
        .frame(width: 62)
    }
}
// MARK: Details

private struct DetailsCard: View {
    @Binding var sessionName: String
    @Binding var date: Date?
    @Binding var duration: String
    @Binding var notes: String
    @State private var showDatePicker = false

    var body: some View {
        Card {
            VStack(spacing: 10) {
                TextField("Session name (optional)", text: $sessionName)
                    .font(.system(size: 17))
                    .modifier(FieldBackground())

                HStack(spacing: 10) {
                    Button { showDatePicker = true } label: {
                        Text(date.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "Date and time")
                            .font(.system(size: 17))
                            .foregroundStyle(date == nil ? Theme.muted.opacity(0.7) : Theme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .modifier(FieldBackground())
                    }
                    .buttonStyle(.plain)

                    TextField("Duration", text: $duration)
                        .font(.system(size: 17))
                        .keyboardType(.numberPad)
                        .onChange(of: duration) { _, new in
                            let digits = new.filter(\.isNumber)
                            if digits != new { duration = digits }
                        }
                        .modifier(FieldBackground())
                        .frame(width: 112)
                }

                TextField("Match notes (optional)", text: $notes, axis: .vertical)
                    .font(.system(size: 16))
                    .lineLimit(2...4)
                    .padding(.vertical, 10)
                    .modifier(FieldBackground())
            }
        }
        .sheet(isPresented: $showDatePicker) {
            DateTimeSheet(date: $date)
                .presentationDetents([.height(540)])
        }
    }
}

private struct DateTimeSheet: View {
    @Binding var date: Date?
    @State private var draft = Date()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            DatePicker("Date and time", selection: $draft)
                .datePickerStyle(.graphical)
                .padding(.horizontal)
                .navigationTitle("Date and time")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { date = draft; dismiss() }
                    }
                }
            Spacer()
        }
        .onAppear { draft = date ?? Date() }
    }
}

// MARK: Players

private struct PlayersCard: View {
    @Binding var participants: [Participant]
    let onDelete: (UUID) -> Void
    let onAdd: () -> Void

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardCaption(text: "Players")
                ForEach($participants) { $participant in
                    PlayerRow(participant: $participant,
                              onDelete: { onDelete(participant.id) })
                }
                Button(action: onAdd) {
                    Label("Add player", systemImage: "plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .labelStyle(AccentIconLabelStyle())
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Theme.stroke, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct AccentIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.icon.foregroundStyle(Theme.accent)
            configuration.title
        }
    }
}

private struct PlayerRow: View {
    @Binding var participant: Participant
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(player: participant.player, size: 40)
            Text(participant.player.name)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
            Spacer(minLength: 4)

            TextField("0", value: $participant.score, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 62, height: 46)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.background))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.stroke))
                .accessibilityLabel("Score for \(participant.player.name)")

            SquareIconButton(systemName: "crown",
                             isOn: participant.isWinner,
                             label: "Mark \(participant.player.name) as winner") {
                participant.isWinner.toggle()
            }
            SquareIconButton(systemName: "trash",
                             isOn: false,
                             label: "Remove \(participant.player.name)",
                             action: onDelete)
        }
    }
}

private struct SquareIconButton: View {
    let systemName: String
    let isOn: Bool
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isOn ? "\(systemName).fill" : systemName)
                .font(.system(size: 18))
                .foregroundStyle(isOn ? .white : Theme.accent)
                .frame(width: 46, height: 46)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isOn ? Theme.accent : Theme.background))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isOn ? .clear : Theme.stroke))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct PlayerAvatarGlyph: View {
    let player: Player?
    var size: CGFloat

    var body: some View {
        if let symbol = player?.avatar?.symbolName {
            Image(systemName: symbol)
                .font(.system(size: size * 0.44, weight: .bold))
                .foregroundStyle(.white)
        } else {
            Text(player?.initial ?? "?")
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(.white)
        }
    }
}

struct AvatarPickerStrip: View {
    @Binding var selection: PlayerAvatar?
    var fallbackInitial: String
    var circleColor: Color

    private var previewLetter: String {
        let trimmed = fallbackInitial.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "A" : String(trimmed.prefix(1)).uppercased()
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                optionButton(avatar: nil, label: "Initial") {
                    Text(previewLetter)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                }

                ForEach(PlayerAvatar.allCases) { avatar in
                    optionButton(avatar: avatar, label: avatar.label) {
                        Image(systemName: avatar.symbolName)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 2)
        }
    }

    private func optionButton<Content: View>(
        avatar: PlayerAvatar?,
        label: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isSelected = selection == avatar
        return Button {
            selection = avatar
        } label: {
            content()
                .frame(width: 38, height: 38)
                .background(Circle().fill(circleColor))
                .padding(3)
                .overlay(
                    Circle()
                        .strokeBorder(isSelected ? Theme.accent : .clear, lineWidth: 2.5)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label) avatar")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct AvatarView: View {
    let player: Player
    let size: CGFloat
    var body: some View {
        PlayerAvatarGlyph(player: player, size: size)
            .frame(width: size, height: size)
            .background(Circle().fill(player.color))
            .accessibilityHidden(true)
    }
}

// MARK: Log button

private struct LogSessionButton: View {
    let isEnabled: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label("Log Session", systemImage: "person.2")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Capsule().fill(Theme.accent))
                .shadow(color: Theme.accent.opacity(0.3), radius: 10, y: 6)
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
    }
}

// MARK: - Add player sheet

struct AddPlayerSheet: View {
    @ObservedObject var store: PlayerStore
    let alreadyAdded: Set<UUID>
    let onPick: (Player) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""
    @State private var selectedAvatar: PlayerAvatar? = nil
    @State private var createError: String?

    private var available: [Player] { store.players.filter { !alreadyAdded.contains($0.id) } }
    private var trimmed: String { newName.trimmingCharacters(in: .whitespaces) }
    private var isDuplicate: Bool { !trimmed.isEmpty && store.exists(name: trimmed) }
    private var canCreate: Bool { !trimmed.isEmpty && !isDuplicate }
    private var nextAvatarColor: Color {
        Theme.avatarPalette[store.players.count % Theme.avatarPalette.count]
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Existing players") {
                    if available.isEmpty {
                        Text("Everyone you know is already in this session.")
                            .foregroundStyle(Theme.muted)
                    }
                    ForEach(available) { player in
                        Button {
                            onPick(player)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                AvatarView(player: player, size: 36)
                                Text(player.name).foregroundStyle(Theme.ink)
                                Spacer()
                                Image(systemName: "plus.circle")
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Add player")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { quickCreateBar }
        }
        .presentationDetents([.medium, .large])
    }

    private var quickCreateBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            CardCaption(text: "New player")
            HStack(spacing: 10) {
                TextField("Name", text: $newName)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .onSubmit(create)
                    .modifier(FieldBackground())
                Button("Create & add", action: create)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(Capsule().fill(Theme.accent))
                    .disabled(!canCreate)
                    .opacity(canCreate ? 1 : 0.45)
            }
            CardCaption(text: "Avatar")
                .padding(.top, 2)
            AvatarPickerStrip(selection: $selectedAvatar,
                              fallbackInitial: trimmed,
                              circleColor: nextAvatarColor)
            if isDuplicate {
                Text("A player with this name already exists. Pick them from the list above.")
                    .font(.footnote)
                    .foregroundStyle(Theme.accent)
            } else if let createError {
                Text(createError)
                    .font(.footnote)
                    .foregroundStyle(Theme.accent)
            }
        }
        .padding(16)
        .background(.bar)
    }

    private func create() {
        guard canCreate else { return }
        do {
            let created = try store.createPlayer(name: trimmed, avatar: selectedAvatar)
            onPick(created)
            dismiss()
        } catch {
            createError = error.localizedDescription
        }
    }
}

#Preview {
    MatchLoggerScreen()
        .environmentObject(AppRouter())
}
