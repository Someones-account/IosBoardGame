//
//  MatchResultScreen.swift
//  TableTop Hub
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Screen

struct MatchResultScreen: View {
    @EnvironmentObject private var router: AppRouter
    let match: LoggedMatch

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                GameHero(game: match.game)

                ResultsCard(participants: rankedParticipants)

                StatsCard(match: match)

                NotesCard(notes: match.notes)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 100)
        }
        .background(Theme.background.ignoresSafeArea())
    }

    private var displayTitle: String {
        let session = match.sessionName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return (session.isEmpty ? match.game.name : session).uppercased()
    }

    private var rankedParticipants: [Participant] {
        match.participants.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.isWinner != rhs.element.isWinner {
                    return lhs.element.isWinner
                }
                let leftScore = lhs.element.score ?? Int.min
                let rightScore = rhs.element.score ?? Int.min
                if leftScore != rightScore { return leftScore > rightScore }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Button { router.closeMatchResult() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.card))
                    .shadow(color: Theme.shadow, radius: 8, y: 3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")

            Text(displayTitle)
                .font(.system(size: 28, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 0)

            Button { router.openEditMatch(match) } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.card))
                    .shadow(color: Theme.shadow, radius: 8, y: 3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Edit match")
        }
        .padding(.top, 8)
    }
}

// MARK: - Hero

private struct GameHero: View {
    let game: Game

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            artwork
                .frame(height: 148)
                .frame(maxWidth: .infinity)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

            GameBanner(game: game)
                .padding(12)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(game.name) artwork")
    }

    @ViewBuilder
    private var artwork: some View {
        #if canImport(UIKit)
        if let imageName = game.imageName, !imageName.isEmpty, let image = UIImage(named: imageName) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            fallbackArtwork
        }
        #else
        fallbackArtwork
        #endif
    }

    private var fallbackArtwork: some View {
        ZStack {
            LinearGradient(colors: [game.color.opacity(0.9), game.color, Color(hex: 0x2A1B14)],
                           startPoint: .topLeading,
                           endPoint: .bottomTrailing)

            Circle()
                .fill(.white.opacity(0.08))
                .frame(width: 190, height: 190)
                .offset(x: 115, y: -45)

            Circle()
                .strokeBorder(.white.opacity(0.10), lineWidth: 18)
                .frame(width: 135, height: 135)
                .offset(x: -125, y: 55)

            HStack(spacing: -10) {
                ForEach(0..<4, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.white.opacity(0.07), lineWidth: 12)
                        .frame(width: 72, height: 72)
                        .rotationEffect(.degrees(Double(index) * 18 - 20))
                }
            }
            .offset(x: 80, y: 30)

            Image(systemName: gameSymbol)
                .font(.system(size: 78, weight: .bold))
                .foregroundStyle(.white.opacity(0.24))
                .offset(x: -80, y: -8)

            Text(game.shortName.uppercased())
                .font(.system(size: 54, weight: .black))
                .tracking(2)
                .foregroundStyle(.white.opacity(0.16))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .offset(x: 45, y: 25)
        }
    }

    private var gameSymbol: String {
        let name = game.name.lowercased()
        if name.contains("catan") { return "mountain.2.fill" }
        if name.contains("homm") || name.contains("heroes") { return "shield.fill" }
        if name.contains("munchkin") { return "flame.fill" }
        return "die.face.5.fill"
    }
}

private struct GameBanner: View {
    let game: Game

    var body: some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text(game.name.uppercased())
                .font(.system(size: 11, weight: .heavy))
                .tracking(0.5)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("TABLETOP HUB")
                .font(.system(size: 6.5, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(.white.opacity(0.78))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Color(hex: 0x1E3D59).opacity(0.94))
        .overlay(Rectangle().strokeBorder(.white.opacity(0.3), lineWidth: 0.5))
    }
}

// MARK: - Results

private struct ResultsCard: View {
    let participants: [Participant]

    var body: some View {
        ResultCard {
            VStack(alignment: .leading, spacing: 14) {
                ResultCaption(text: "Results")

                ForEach(Array(participants.enumerated()), id: \.element.id) { index, participant in
                    ResultRow(rank: index + 1, participant: participant)
                }
            }
        }
    }
}

private struct ResultRow: View {
    let rank: Int
    let participant: Participant

    var body: some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .frame(width: 18, alignment: .leading)

            ZStack {
                Circle().fill(participant.player.color)
                Text(participant.player.initial)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 36, height: 36)
            .accessibilityHidden(true)

            Text(participant.player.name)
                .font(.system(size: 16.5, weight: .bold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)

            Spacer(minLength: 8)

            if participant.isWinner {
                Image(systemName: "crown.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: 0xE06A24))
                    .accessibilityLabel("Winner")
            }

            Text(participant.score.map(String.init) ?? "–")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(minWidth: 28, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(rank). \(participant.player.name), \(participant.score.map(String.init) ?? "no score")\(participant.isWinner ? ", winner" : "")")
    }
}

// MARK: - Stats

private struct StatsCard: View {
    let match: LoggedMatch

    private var durationText: String {
        match.durationMinutes.map { "\($0) min." } ?? "Not recorded"
    }

    private var dateText: String {
        match.date.formatted(date: .abbreviated, time: .omitted)
    }

    var body: some View {
        ResultCard {
            VStack(spacing: 10) {
                StatRow(label: "Duration", value: durationText)
                StatRow(label: "Played", value: dateText)
            }
        }
    }
}

private struct StatRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Notes

private struct NotesCard: View {
    let notes: String?

    private var trimmedNotes: String? {
        let value = notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? nil : value
    }

    var body: some View {
        ResultCard {
            VStack(alignment: .leading, spacing: 10) {
                ResultCaption(text: "Notes")

                if let notes = trimmedNotes {
                    Text(notes)
                        .font(.system(size: 15.5, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text("No notes were added for this match.")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                }
            }
        }
    }
}

// MARK: - Shared pieces

private struct ResultCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Theme.card)
                    .shadow(color: Theme.shadow, radius: 10, y: 4)
            )
    }
}

private struct ResultCaption: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 12, weight: .semibold))
            .tracking(1.4)
            .foregroundStyle(Theme.muted)
            .accessibilityAddTraits(.isHeader)
    }
}

#Preview {
    MatchResultScreen(match: MatchStore().matches.first ?? LoggedMatch(
        game: GameStore.defaults[0],
        sessionName: nil,
        date: Date(),
        durationMinutes: 78,
        participants: [
            Participant(player: PlayerStore.demoPlayers[0], score: 12, isWinner: true),
            Participant(player: PlayerStore.demoPlayers[1], score: 8)
        ],
        notes: "Sample match preview."
    ))
    .environmentObject(AppRouter())
}
