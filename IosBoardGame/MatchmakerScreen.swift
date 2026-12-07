//
//  MatchmakerScreen.swift
//  TableTop Hub
//

import SwiftUI

// MARK: - Model

enum TournamentType: String, CaseIterable, Identifiable {
    case single = "Single Elimination"
    case double = "Double Elimination"

    var id: String { rawValue }
    var fieldTitle: String { rawValue.uppercased() }
}

struct BracketSlot: Identifiable, Hashable {
    let id = UUID()
    var player: Player?
    var isBye = false
}

struct BracketMatch: Identifiable, Hashable {
    let id = UUID()
    var slots: [BracketSlot]
    var winnerID: UUID?
}

struct BracketRound: Identifiable, Hashable {
    let id = UUID()
    var label: String
    var matches: [BracketMatch]
}

struct TournamentBracket {
    var winners: [BracketRound]
    var losers: [BracketRound] = []
    var grandFinal: BracketMatch?

    var isDoubleElimination: Bool { !losers.isEmpty || grandFinal != nil }

    var champion: Player? {
        if isDoubleElimination {
            guard let gf = grandFinal, let winID = gf.winnerID else { return nil }
            return gf.slots.first(where: { $0.player?.id == winID })?.player
        } else {
            guard let finalMatch = winners.last?.matches.first, let winID = finalMatch.winnerID else { return nil }
            return finalMatch.slots.first(where: { $0.player?.id == winID })?.player
        }
    }

    mutating func selectWinner(playerID: UUID, matchID: UUID) {
        // 1. Check Winners Bracket
        for r in winners.indices {
            if let m = winners[r].matches.firstIndex(where: { $0.id == matchID }) {
                let match = winners[r].matches[m]
                guard let winnerPlayer = match.slots.first(where: { $0.player?.id == playerID })?.player else { return }
                let loserPlayer = match.slots.first(where: { $0.player != nil && $0.player?.id != playerID })?.player

                winners[r].matches[m].winnerID = playerID

                // Advance winner to next winners round
                if r + 1 < winners.count {
                    let nextMatchIndex = m / 2
                    let nextSlotIndex = m % 2
                    if nextMatchIndex < winners[r + 1].matches.count {
                        winners[r + 1].matches[nextMatchIndex].slots[nextSlotIndex].player = winnerPlayer
                        winners[r + 1].matches[nextMatchIndex].winnerID = nil
                    }
                } else if isDoubleElimination {
                    // Winners final champion enters Grand Final slot 0
                    grandFinal?.slots[0].player = winnerPlayer
                    grandFinal?.winnerID = nil
                }

                // Drop loser into Losers Bracket if double elimination
                if isDoubleElimination, let loserPlayer, !losers.isEmpty {
                    if r == 0 {
                        let targetMatch = m / 2
                        let targetSlot = m % 2
                        if targetMatch < losers[0].matches.count {
                            losers[0].matches[targetMatch].slots[targetSlot].player = loserPlayer
                            losers[0].matches[targetMatch].winnerID = nil
                        }
                    } else {
                        let targetRound = min(losers.count - 1, r * 2 - 1)
                        let targetMatch = m % losers[targetRound].matches.count
                        losers[targetRound].matches[targetMatch].slots[1].player = loserPlayer
                        losers[targetRound].matches[targetMatch].winnerID = nil
                    }
                }
                return
            }
        }

        // 2. Check Losers Bracket
        for r in losers.indices {
            if let m = losers[r].matches.firstIndex(where: { $0.id == matchID }) {
                let match = losers[r].matches[m]
                guard let winnerPlayer = match.slots.first(where: { $0.player?.id == playerID })?.player else { return }
                losers[r].matches[m].winnerID = playerID

                if r + 1 < losers.count {
                    let nextCount = losers[r + 1].matches.count
                    let currentCount = losers[r].matches.count
                    if nextCount == currentCount {
                        losers[r + 1].matches[m].slots[0].player = winnerPlayer
                        losers[r + 1].matches[m].winnerID = nil
                    } else {
                        let nextMatch = m / 2
                        let nextSlot = m % 2
                        if nextMatch < nextCount {
                            losers[r + 1].matches[nextMatch].slots[nextSlot].player = winnerPlayer
                            losers[r + 1].matches[nextMatch].winnerID = nil
                        }
                    }
                } else {
                    // Losers final champion enters Grand Final slot 1
                    grandFinal?.slots[1].player = winnerPlayer
                    grandFinal?.winnerID = nil
                }
                return
            }
        }

        // 3. Check Grand Final
        if grandFinal?.id == matchID {
            grandFinal?.winnerID = playerID
        }
    }
}

enum BracketBuilder {
    static func build(type: TournamentType, participants: [Player]) -> TournamentBracket? {
        guard participants.count >= 2 else { return nil }
        switch type {
        case .single:
            return TournamentBracket(winners: singleElimination(participants))
        case .double:
            return doubleElimination(participants)
        }
    }

    // MARK: Single elimination

    private static func singleElimination(_ participants: [Player]) -> [BracketRound] {
        let size = nextPowerOfTwo(participants.count)
        let byes = size - participants.count

        var firstRoundMatches: [BracketMatch] = []
        var index = 0

        for _ in 0..<byes {
            let p = participants[index]
            firstRoundMatches.append(BracketMatch(
                slots: [
                    BracketSlot(player: p),
                    BracketSlot(player: nil, isBye: true)
                ],
                winnerID: p.id
            ))
            index += 1
        }

        while index < participants.count {
            firstRoundMatches.append(BracketMatch(slots: [
                BracketSlot(player: participants[index]),
                BracketSlot(player: participants[index + 1])
            ]))
            index += 2
        }

        var rounds: [BracketRound] = [
            BracketRound(label: roundLabel(matches: firstRoundMatches.count, roundIndex: 0),
                         matches: firstRoundMatches)
        ]

        var current: [Player?] = firstRoundMatches.map { match in
            let a = match.slots[0].player
            let b = match.slots[1].player
            if a != nil && b != nil { return nil }
            return a ?? b
        }

        var roundIndex = 1
        while current.count > 1 {
            var next: [Player?] = []
            var matches: [BracketMatch] = []

            for i in stride(from: 0, to: current.count, by: 2) {
                let a = current[i]
                let b = current[i + 1]
                matches.append(BracketMatch(slots: [
                    BracketSlot(player: a),
                    BracketSlot(player: b)
                ]))
                next.append(nil)
            }

            rounds.append(BracketRound(label: roundLabel(matches: matches.count, roundIndex: roundIndex),
                                       matches: matches))
            current = next
            roundIndex += 1
        }

        return rounds
    }

    // MARK: Double elimination

    private static func doubleElimination(_ participants: [Player]) -> TournamentBracket {
        let winners = singleElimination(participants)
        let size = nextPowerOfTwo(participants.count)
        let winnerRoundCount = Int(log2(Double(size)))
        let losersRoundCount = max(1, 2 * winnerRoundCount - 2)

        var losers: [BracketRound] = []
        for round in 0..<losersRoundCount {
            let matchesInRound = max(1, size / Int(pow(2.0, Double(round / 2 + 2))))
            let matches = (0..<matchesInRound).map { _ in
                BracketMatch(slots: [BracketSlot(player: nil), BracketSlot(player: nil)])
            }
            losers.append(BracketRound(label: "Losers round \(round + 1)", matches: matches))
        }

        let grandFinal = BracketMatch(slots: [BracketSlot(player: nil), BracketSlot(player: nil)])
        return TournamentBracket(winners: winners, losers: losers, grandFinal: grandFinal)
    }

    // MARK: Helpers

    private static func nextPowerOfTwo(_ value: Int) -> Int {
        var size = 1
        while size < value { size *= 2 }
        return size
    }

    private static func roundLabel(matches: Int, roundIndex: Int) -> String {
        switch matches {
        case 1: return "Final"
        case 2: return "Semifinals"
        case 4: return "Quarterfinals"
        default: return "Round \(roundIndex + 1)"
        }
    }
}

private enum MatchmakerStyle {
    static let field = Color(light: 0xEAD8CF, dark: 0x352924)
    static let chip = Color(light: 0xEFA183, dark: 0x7A4232)
}

// MARK: - Screen

struct MatchmakerScreen: View {
    @EnvironmentObject private var router: AppRouter
    @ObservedObject private var playerStore = PlayerStore.shared
    @ObservedObject private var gameStore = GameStore.shared
    @ObservedObject private var matchStore = MatchStore.shared

    @State private var tournamentType: TournamentType = .single
    @State private var selectedGameID: UUID? = GameStore.shared.games.first?.id
    @State private var participants: [Player] = Array(PlayerStore.shared.players.prefix(4))
    @State private var newName = ""
    @State private var selectedAvatar: PlayerAvatar? = nil
    @State private var bracket: TournamentBracket? =
        BracketBuilder.build(type: .single, participants: Array(PlayerStore.shared.players.prefix(4)))
    @State private var errorMessage: String?
    @State private var savedBanner = false

    private var canGenerate: Bool { participants.count >= 2 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                setupCard
                bracketCard
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 100)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background.ignoresSafeArea())
        .alert("Couldn't add participant",
               isPresented: Binding(get: { errorMessage != nil },
                                    set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .alert("Tournament logged", isPresented: $savedBanner) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("The tournament results have been saved to Match History.")
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 14) {
            Button { router.closeMatchmaker() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.card))
                    .shadow(color: Theme.shadow, radius: 8, y: 3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")

            Text("Matchmaker")
                .font(.system(size: 32, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)

            Spacer()
        }
        .padding(.top, 8)
    }

    // MARK: Setup card

    private var setupCard: some View {
        MatchmakerCard {
            VStack(alignment: .leading, spacing: 14) {
                SectionCaption(text: "Game & Tournament type")

                Menu {
                    Picker("Game", selection: $selectedGameID) {
                        ForEach(gameStore.games) { game in
                            Text(game.name).tag(Optional(game.id))
                        }
                    }
                } label: {
                    HStack {
                        let currentGame = gameStore.games.first { $0.id == selectedGameID } ?? gameStore.games.first
                        Text((currentGame?.name ?? "Select Game").uppercased())
                            .font(.system(size: 14, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.muted)
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(MatchmakerStyle.field))
                }

                Menu {
                    Picker("Tournament type", selection: $tournamentType) {
                        ForEach(TournamentType.allCases) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                } label: {
                    HStack {
                        Text(tournamentType.fieldTitle)
                            .font(.system(size: 14, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.muted)
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(MatchmakerStyle.field))
                    .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
                .accessibilityLabel("Tournament type, \(tournamentType.rawValue)")

                HStack {
                    SectionCaption(text: "Participants")
                    Spacer()
                    Menu("Add from library") {
                        let available = playerStore.players.filter { p in
                            !participants.contains(where: { $0.id == p.id })
                        }
                        if available.isEmpty {
                            Text("All saved players added")
                        } else {
                            ForEach(available) { player in
                                Button(player.name) {
                                    withAnimation {
                                        participants.append(player)
                                        bracket = nil
                                    }
                                }
                            }
                        }
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.accent)
                }
                .padding(.top, 2)

                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(participants) { player in
                        ParticipantChip(player: player) {
                            remove(player)
                        }
                    }
                }

                HStack(spacing: 8) {
                    TextField("ADD A NAME", text: $newName)
                        .font(.system(size: 15, weight: .semibold))
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .onSubmit(addParticipant)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 48)
                        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(MatchmakerStyle.field))

                    if !newName.trimmingCharacters(in: .whitespaces).isEmpty {
                        Button(action: addParticipant) {
                            Image(systemName: "plus")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 48, height: 48)
                                .background(Circle().fill(Theme.accent))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Add participant")
                    }
                }

                let trimmedNewName = newName.trimmingCharacters(in: .whitespaces)
                if !trimmedNewName.isEmpty && !playerStore.exists(name: trimmedNewName) {
                    AvatarPickerStrip(
                        selection: $selectedAvatar,
                        fallbackInitial: trimmedNewName,
                        circleColor: Theme.avatarPalette[playerStore.players.count % Theme.avatarPalette.count]
                    )
                }

                Button(action: generateBracket) {
                    Text("GENERATE BRACKET")
                        .font(.system(size: 14, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.accent))
                }
                .buttonStyle(.plain)
                .disabled(!canGenerate)
                .opacity(canGenerate ? 1 : 0.45)
                .padding(.top, 2)
            }
        }
        .onChange(of: tournamentType) { _, _ in
            if bracket != nil { generateBracket() }
        }
    }

    // MARK: Bracket card

    private var bracketCard: some View {
        MatchmakerCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    SectionCaption(text: "Tournament bracket")
                    Spacer()
                    if bracket != nil {
                        Text("Tap a player to advance")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.muted)
                    }
                }

                if let bracket {
                    if let champion = bracket.champion {
                        HStack(spacing: 10) {
                            Image(systemName: "crown.fill")
                                .foregroundStyle(Color(hex: 0xE06A24))
                            Text("Champion: \(champion.name)")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            Button("Save Result") {
                                saveTournamentResult(champion: champion)
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Theme.accent))
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.badgeBg))
                    }

                    if bracket.isDoubleElimination {
                        bracketSection(title: "Winners bracket", rounds: bracket.winners)

                        if !bracket.losers.isEmpty {
                            bracketSection(title: "Losers bracket", rounds: bracket.losers)
                                .padding(.top, 4)
                        }

                        if let grandFinal = bracket.grandFinal {
                            VStack(alignment: .leading, spacing: 10) {
                                SubCaption(text: "Grand final")
                                BracketView(rounds: [
                                    BracketRound(label: "Grand final", matches: [grandFinal])
                                ]) { matchID, playerID in
                                    withAnimation {
                                        self.bracket?.selectWinner(playerID: playerID, matchID: matchID)
                                    }
                                }
                            }
                            .padding(.top, 4)
                        }
                    } else {
                        BracketView(rounds: bracket.winners) { matchID, playerID in
                            withAnimation {
                                self.bracket?.selectWinner(playerID: playerID, matchID: matchID)
                            }
                        }
                    }
                } else {
                    BracketEmptyState(canGenerate: canGenerate)
                }
            }
        }
    }

    private func bracketSection(title: String, rounds: [BracketRound]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SubCaption(text: title)
            BracketView(rounds: rounds) { matchID, playerID in
                withAnimation {
                    self.bracket?.selectWinner(playerID: playerID, matchID: matchID)
                }
            }
        }
    }

    // MARK: Actions

    private func addParticipant() {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        guard !participants.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else {
            errorMessage = "“\(name)” is already in this tournament."
            return
        }

        let player: Player
        if let existing = playerStore.players.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            player = existing
        } else if let created = try? playerStore.createPlayer(name: name, avatar: selectedAvatar) {
            player = created
        } else {
            player = Player(name: name, colorIndex: participants.count, avatar: selectedAvatar)
        }

        withAnimation {
            participants.append(player)
            newName = ""
            selectedAvatar = nil
            bracket = nil
        }
    }

    private func remove(_ player: Player) {
        withAnimation {
            participants.removeAll { $0.id == player.id }
            bracket = nil
        }
    }

    private func generateBracket() {
        guard canGenerate else { return }
        withAnimation {
            bracket = BracketBuilder.build(type: tournamentType, participants: participants)
        }
    }

    private func saveTournamentResult(champion: Player) {
        guard let game = gameStore.games.first(where: { $0.id == selectedGameID }) ?? gameStore.games.first else { return }
        let matchParticipants = participants.map {
            Participant(player: $0, score: $0.id == champion.id ? 1 : 0, isWinner: $0.id == champion.id)
        }
        let logged = LoggedMatch(
            game: game,
            sessionName: "\(tournamentType.rawValue) Tournament",
            date: Date(),
            durationMinutes: nil,
            participants: matchParticipants,
            notes: "Winner of \(participants.count)-player \(tournamentType.rawValue.lowercased()) bracket."
        )
        try? matchStore.save(logged)
        savedBanner = true
    }
}

// MARK: - Layout helpers

private struct SectionCaption: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 12, weight: .semibold))
            .tracking(1.4)
            .foregroundStyle(Theme.muted)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct SubCaption: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10.5, weight: .bold))
            .tracking(1.1)
            .foregroundStyle(Theme.muted)
    }
}

private struct MatchmakerCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Theme.card)
                    .shadow(color: Theme.shadow, radius: 12, y: 5)
            )
    }
}

private struct ParticipantChip: View {
    let player: Player
    let onRemove: () -> Void

    var body: some View {
        Button(action: onRemove) {
            Text(player.name.uppercased())
                .font(.system(size: 13, weight: .bold))
                .tracking(0.4)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 15)
                .frame(minHeight: 40)
                .background(Capsule().fill(MatchmakerStyle.chip))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive, action: onRemove) {
                Label("Remove", systemImage: "trash")
            }
        }
        .accessibilityLabel("\(player.name), participant")
        .accessibilityHint("Removes this participant")
    }
}

private struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widestRow: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            widestRow = max(widestRow, x + size.width)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: min(widestRow, maxWidth), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y),
                          anchor: .topLeading,
                          proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Bracket

private struct BracketView: View {
    let rounds: [BracketRound]
    let onSelectWinner: (UUID, UUID) -> Void

    private let cardWidth: CGFloat = 150
    private let cardHeight: CGFloat = 92
    private let rowGap: CGFloat = 14
    private let columnGap: CGFloat = 34

    private var maxMatches: Int { rounds.map(\.matches.count).max() ?? 0 }
    private var contentHeight: CGFloat {
        guard maxMatches > 0 else { return 0 }
        return CGFloat(maxMatches) * cardHeight + CGFloat(maxMatches - 1) * rowGap
    }
    private var contentWidth: CGFloat {
        guard !rounds.isEmpty else { return 0 }
        return CGFloat(rounds.count) * cardWidth + CGFloat(rounds.count - 1) * columnGap
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            ZStack(alignment: .topLeading) {
                BracketConnectors(rounds: rounds,
                                  cardWidth: cardWidth,
                                  cardHeight: cardHeight,
                                  rowGap: rowGap,
                                  columnGap: columnGap)
                    .frame(width: contentWidth, height: contentHeight)

                HStack(alignment: .top, spacing: columnGap) {
                    ForEach(Array(rounds.enumerated()), id: \.element.id) { index, round in
                        VStack(spacing: spacing(for: index)) {
                            ForEach(round.matches) { match in
                                BracketMatchCard(match: match) { playerID in
                                    onSelectWinner(match.id, playerID)
                                }
                                .frame(width: cardWidth, height: cardHeight)
                            }
                        }
                        .padding(.top, topOffset(for: index))
                    }
                }
            }
            .frame(width: contentWidth, height: contentHeight, alignment: .topLeading)
            .padding(.vertical, 4)
        }
    }

    private func spacing(for round: Int) -> CGFloat {
        CGFloat(1 << round) * (cardHeight + rowGap) - cardHeight
    }

    private func topOffset(for round: Int) -> CGFloat {
        CGFloat((1 << round) - 1) * (cardHeight + rowGap) / 2
    }
}

private struct BracketConnectors: View {
    let rounds: [BracketRound]
    let cardWidth: CGFloat
    let cardHeight: CGFloat
    let rowGap: CGFloat
    let columnGap: CGFloat

    var body: some View {
        Canvas { context, _ in
            guard rounds.count > 1 else { return }

            for round in 0..<(rounds.count - 1) {
                let sourceX = CGFloat(round) * (cardWidth + columnGap) + cardWidth
                let targetX = CGFloat(round + 1) * (cardWidth + columnGap)
                let midX = sourceX + columnGap * 0.55
                let sources = rounds[round].matches.count
                let targets = rounds[round + 1].matches.count

                for targetIndex in 0..<targets {
                    let targetY = centerY(round: round + 1, index: targetIndex)
                    for sourceIndex in [targetIndex * 2, targetIndex * 2 + 1] where sourceIndex < sources {
                        let sourceY = centerY(round: round, index: sourceIndex)
                        var path = Path()
                        path.move(to: CGPoint(x: sourceX, y: sourceY))
                        path.addCurve(to: CGPoint(x: targetX, y: targetY),
                                      control1: CGPoint(x: midX, y: sourceY),
                                      control2: CGPoint(x: midX, y: targetY))
                        context.stroke(path,
                                       with: .color(Theme.ink.opacity(0.62)),
                                       lineWidth: 1.6)
                    }
                }
            }
        }
    }

    private func centerY(round: Int, index: Int) -> CGFloat {
        let step = CGFloat(1 << round) * (cardHeight + rowGap)
        let top = CGFloat((1 << round) - 1) * (cardHeight + rowGap) / 2
        return top + cardHeight / 2 + CGFloat(index) * step
    }
}

private struct BracketMatchCard: View {
    let match: BracketMatch
    let onTapPlayer: (UUID) -> Void

    var body: some View {
        VStack(spacing: 2) {
            ForEach(match.slots) { slot in
                Button {
                    if let id = slot.player?.id {
                        onTapPlayer(id)
                    }
                } label: {
                    BracketSlotRow(slot: slot, isWinner: match.winnerID == slot.player?.id)
                }
                .buttonStyle(.plain)
                .disabled(slot.player == nil)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.card)
                .shadow(color: Theme.shadow, radius: 6, y: 2)
        )
    }
}

private struct BracketSlotRow: View {
    let slot: BracketSlot
    let isWinner: Bool

    private var title: String {
        if let player = slot.player { return player.name }
        return slot.isBye ? "Bye" : "?"
    }

    var body: some View {
        HStack(spacing: 8) {
            avatar
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(slot.player == nil ? Theme.muted : Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if isWinner {
                Image(systemName: "crown.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(Color(hex: 0xE06A24))
            }
        }
        .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
    }

    private var avatar: some View {
        ZStack {
            Circle()
                .fill(slot.player?.color ?? Color(hex: 0x8E8E8E))
            PlayerAvatarGlyph(player: slot.player, size: 30)
        }
        .frame(width: 30, height: 30)
        .overlay(Circle().strokeBorder(Theme.card, lineWidth: 2))
        .shadow(color: Theme.shadow, radius: 2, y: 1)
        .accessibilityHidden(true)
    }
}

private struct BracketEmptyState: View {
    let canGenerate: Bool

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "trophy")
                .font(.system(size: 30))
                .foregroundStyle(Theme.muted)
            Text(canGenerate ? "Generate a bracket to see the matchups."
                             : "Add at least two participants to make a bracket.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

// MARK: - Preview

#Preview {
    MatchmakerScreen()
        .environmentObject(AppRouter())
}
