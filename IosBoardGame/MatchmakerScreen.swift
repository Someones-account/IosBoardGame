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

        // Give the byes their own matches so no match is bye vs. bye.
        for _ in 0..<byes {
            firstRoundMatches.append(BracketMatch(slots: [
                BracketSlot(player: participants[index]),
                BracketSlot(player: nil, isBye: true)
            ]))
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
                next.append(a ?? b)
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
        let losersRoundCount = max(0, 2 * winnerRoundCount - 2)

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

// MARK: - Mock data

private enum MatchmakerMock {
    static let participants: [Player] = [
        Player(name: "Nikita", colorIndex: 5),
        Player(name: "Alex", colorIndex: 6),
        Player(name: "Masha", colorIndex: 0),
        Player(name: "Ned", colorIndex: 4)
    ]
}

private enum MatchmakerStyle {
    static let field = Color(hex: 0xEAD8CF)
    static let chip = Color(hex: 0xEFA183)
}

// MARK: - Screen

struct MatchmakerScreen: View {
    @EnvironmentObject private var router: AppRouter

    @State private var tournamentType: TournamentType = .single
    @State private var participants: [Player] = MatchmakerMock.participants
    @State private var newName = ""
    @State private var bracket: TournamentBracket? =
        BracketBuilder.build(type: .single, participants: MatchmakerMock.participants)
    @State private var errorMessage: String?

    private var canGenerate: Bool { participants.count >= 2 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                setupCard
                bracketCard
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 24)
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
                SectionCaption(text: "Tournament type")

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

                SectionCaption(text: "Participants")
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
                SectionCaption(text: "Tournament bracket")

                if let bracket {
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
                                ])
                            }
                            .padding(.top, 4)
                        }
                    } else {
                        BracketView(rounds: bracket.winners)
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
            BracketView(rounds: rounds)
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

        let usedColors = Set(participants.map(\.colorIndex))
        let colorIndex = (0..<Theme.avatarPalette.count).first { !usedColors.contains($0) }
            ?? participants.count
        let player = Player(name: name, colorIndex: colorIndex)
        withAnimation {
            participants.append(player)
            newName = ""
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
                                BracketMatchCard(match: match)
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

    var body: some View {
        VStack(spacing: 2) {
            ForEach(match.slots) { slot in
                BracketSlotRow(slot: slot, isWinner: match.winnerID == slot.player?.id)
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
            Text(slot.player?.initial ?? "?")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(width: 30, height: 30)
        .overlay(Circle().strokeBorder(.white, lineWidth: 2))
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
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AppTabBar(selection: .constant(.home))
        }
}
