//
//  DashboardScreen.swift
//  TableTop Hub
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Dashboard Palette

private enum DashboardPalette {
    static let background         = Theme.background
    static let card               = Theme.card
    static let innerSurface       = Color(light: 0xFDFBF8, dark: 0x2A231F)
    static let border             = Theme.stroke
    static let dashedBorder       = Color(light: 0xC9C0B9, dark: 0x4A3F39)
    static let primaryText        = Theme.ink
    static let secondaryText      = Theme.muted
    static let accent             = Theme.accent
    static let accentDark         = Color(light: 0xA94832, dark: 0xB84E35)
    static let seeAllText         = Color(light: 0x7C3A2D, dark: 0xEC9B84)
    static let badgeBackground    = Theme.badgeBg
    static let activeGreen        = Color(light: 0x5C9876, dark: 0x6BB088)
    static let chevronGray        = Color(light: 0xAAA29C, dark: 0x8F827A)
    static let rowChevronGray     = Color(light: 0xB4ADA7, dark: 0x857870)
    static let headerButtonBg     = Color(light: 0xFFFFFF, dark: 0x2A231F, lightAlpha: 0.72, darkAlpha: 0.92)
    static let headerButtonShadow = Color(light: 0x3D2B22, dark: 0x000000, lightAlpha: 0.05, darkAlpha: 0.3)
    static let cardShadow         = Theme.shadow

    static let avatarGradients: [[Color]] = [
        [Color(hex: 0x3358B4), Color(hex: 0x269FC7)],
        [Color(hex: 0x0E6649), Color(hex: 0x46C726)],
        [Color(hex: 0xAE180A), Color(hex: 0xED841B)],
        [Color(hex: 0x7B3FA0), Color(hex: 0xC46BAE)],
        [Color(hex: 0xB87333), Color(hex: 0xE6B35C)]
    ]

    static func gradient(for colorIndex: Int) -> [Color] {
        avatarGradients[abs(colorIndex) % avatarGradients.count]
    }
}

// MARK: - Dashboard Screen

struct Dashboard: View {
    @Binding var tab: AppTab

    @EnvironmentObject private var router: AppRouter
    @ObservedObject private var matchStore = MatchStore.shared
    @ObservedObject private var playerStore = PlayerStore.shared
    @ObservedObject private var gameStore = GameStore.shared

    @State private var selectedGameID: UUID? = GameStore.shared.games.first?.id
    @State private var joinedPlayerIDs: [UUID] = []
    @State private var inactivePlayerIDs: Set<UUID> = []
    @State private var showAddPlayerSheet = false

    init(tab: Binding<AppTab> = .constant(.home)) {
        _tab = tab
    }

    private var selectedGame: Game {
        if let id = selectedGameID, let found = gameStore.game(id: id) {
            return found
        }
        return gameStore.games.first ?? GameStore.defaults[0]
    }

    private var joinedPlayers: [Player] {
        joinedPlayerIDs.compactMap { id in
            playerStore.players.first { $0.id == id }
        }
    }

    private var activeTablePlayers: [Player] {
        joinedPlayers.filter { !inactivePlayerIDs.contains($0.id) }
    }

    private var recentMatches: [LoggedMatch] {
        Array(matchStore.matches.sorted { $0.date > $1.date }.prefix(3))
    }

    private var gamesPlayedStat: String {
        "\(matchStore.matches.count)"
    }

    private var favoriteGameStat: String {
        guard !matchStore.matches.isEmpty else { return "—" }
        let counts = Dictionary(grouping: matchStore.matches, by: { $0.game.name }).mapValues(\.count)
        return counts.max(by: { $0.value < $1.value })?.key ?? "—"
    }

    private var topChampionStat: String {
        guard !matchStore.matches.isEmpty else { return "—" }
        let winnerNames = matchStore.matches.flatMap { $0.winners.map(\.player.name) }
        let counts = Dictionary(grouping: winnerNames, by: { $0 }).mapValues(\.count)
        return counts.max(by: { $0.value < $1.value })?.key ?? "—"
    }

    var body: some View {
        VStack(spacing: 0) {
            headerView

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 14) {
                    tonightsTableCard
                    statsCard
                    recentMatchesSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 100)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(DashboardPalette.background.ignoresSafeArea())
        .onAppear {
            if selectedGameID == nil {
                selectedGameID = gameStore.games.first?.id
            }
            if joinedPlayerIDs.isEmpty {
                joinedPlayerIDs = Array(playerStore.players.prefix(3).map(\.id))
            }
        }
        .sheet(isPresented: $showAddPlayerSheet) {
            AddPlayerSheet(
                store: playerStore,
                alreadyAdded: Set(joinedPlayerIDs)
            ) { player in
                if !joinedPlayerIDs.contains(player.id) {
                    withAnimation { joinedPlayerIDs.append(player.id) }
                }
            }
        }
    }

    // MARK: - Header

    private var headerView: some View {
        HStack {
            Text("Dashboard")
                .font(.system(size: 31, weight: .bold))
                .tracking(-1.05)
                .foregroundStyle(DashboardPalette.primaryText)
                .accessibilityAddTraits(.isHeader)

            Spacer()

            HStack(spacing: 8) {
                DashboardHeaderButton(systemImage: "trophy", label: "Matchmaker") {
                    router.openMatchmaker()
                }
                DashboardHeaderButton(systemImage: "magnifyingglass", label: "Search matches") {
                    tab = .history
                }
                DashboardHeaderButton(systemImage: "gearshape", label: "Settings") {
                    router.openSettings()
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 10)
    }

    // MARK: - Card 1: Tonight's Table

    private var tonightsTableCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("TONIGHT'S TABLE")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.15)
                .foregroundStyle(DashboardPalette.secondaryText)
                .padding(.leading, 2)

            Menu {
                ForEach(gameStore.games) { game in
                    Button {
                        selectedGameID = game.id
                    } label: {
                        if game.id == selectedGame.id {
                            Label(game.name, systemImage: "checkmark")
                        } else {
                            Text(game.name)
                        }
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    DashboardGameThumbnail(
                        imageName: selectedGame.imageName ?? "",
                        shortName: selectedGame.shortName,
                        fallbackColor: selectedGame.color,
                        size: 43
                    )

                    Text(selectedGame.name)
                        .font(.system(size: 16, weight: .semibold))
                        .tracking(-0.25)
                        .foregroundStyle(DashboardPalette.primaryText)

                    Spacer()

                    HStack(spacing: 6) {
                        Text("Choose Game")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(DashboardPalette.accent)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(DashboardPalette.chevronGray)
                    }
                }
                .padding(.vertical, 6)
                .padding(.leading, 7)
                .padding(.trailing, 11)
                .frame(minHeight: 56)
                .background(DashboardPalette.innerSurface)
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .stroke(DashboardPalette.border, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .padding(.top, 10)

            HStack {
                Text("Players")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DashboardPalette.primaryText)

                Spacer()

                Text("\(activeTablePlayers.count) ready · \(joinedPlayers.count) at table")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(DashboardPalette.secondaryText)
            }
            .padding(.horizontal, 2)
            .padding(.top, 15)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(joinedPlayers) { player in
                        let isActive = !inactivePlayerIDs.contains(player.id)
                        Button {
                            if isActive {
                                inactivePlayerIDs.insert(player.id)
                            } else {
                                inactivePlayerIDs.remove(player.id)
                            }
                        } label: {
                            DashboardPlayerAvatar(player: player, isActive: isActive)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                joinedPlayerIDs.removeAll { $0 == player.id }
                                inactivePlayerIDs.remove(player.id)
                            } label: {
                                Label("Remove from table", systemImage: "trash")
                            }
                        }
                    }

                    Button {
                        showAddPlayerSheet = true
                    } label: {
                        ZStack {
                            Circle()
                                .fill(DashboardPalette.innerSurface)
                                .frame(width: 45, height: 45)
                                .overlay(
                                    Circle()
                                        .stroke(
                                            DashboardPalette.dashedBorder,
                                            style: StrokeStyle(lineWidth: 1, dash: [3, 3])
                                        )
                                )

                            Image(systemName: "plus")
                                .font(.system(size: 17, weight: .light))
                                .foregroundStyle(DashboardPalette.accent)
                        }
                    }
                    .buttonStyle(.plain)
                    .frame(width: 50)
                    .accessibilityLabel("Add player")
                }
                .padding(.top, 9)
                .padding(.bottom, 2)
            }

            Button {
                let playersForSession = activeTablePlayers.isEmpty ? joinedPlayers : activeTablePlayers
                router.startSession(game: selectedGame, players: playersForSession)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "person.2")
                        .font(.system(size: 15, weight: .semibold))

                    Text("Start Session")
                        .font(.system(size: 15, weight: .semibold))
                        .tracking(-0.1)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 45)
                .background(DashboardPalette.accent)
                .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
                .shadow(color: DashboardPalette.accent.opacity(0.24), radius: 8, x: 0, y: 7)
            }
            .buttonStyle(.plain)
            .padding(.top, 15)
        }
        .padding(16)
        .background(DashboardPalette.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(DashboardPalette.border, lineWidth: 1)
        )
        .shadow(color: DashboardPalette.cardShadow, radius: 11, x: 0, y: 7)
    }

    // MARK: - Card 2: At a Glance Stats

    private var statsCard: some View {
        HStack(spacing: 0) {
            DashboardStatColumn(value: gamesPlayedStat, label: "Games Played")

            dividerLine

            DashboardStatColumn(value: favoriteGameStat, label: "Favorite Game")

            dividerLine

            DashboardStatColumn(value: topChampionStat, label: "Top Champion 👑")
        }
        .frame(height: 81)
        .background(DashboardPalette.card)
        .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .stroke(DashboardPalette.border, lineWidth: 1)
        )
        .shadow(color: DashboardPalette.cardShadow, radius: 11, x: 0, y: 7)
    }

    private var dividerLine: some View {
        Rectangle()
            .fill(DashboardPalette.border)
            .frame(width: 1, height: 41)
    }

    // MARK: - Section 3: Recent Matches

    private var recentMatchesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("RECENT MATCHES")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.05)
                    .foregroundStyle(DashboardPalette.secondaryText)

                Spacer()

                Button {
                    tab = .history
                } label: {
                    Text("See All ›")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(DashboardPalette.seeAllText)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 3)

            if recentMatches.isEmpty {
                VStack(spacing: 6) {
                    Text("No matches logged yet")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(DashboardPalette.primaryText)
                    Text("Tap Start Session above to record your first game.")
                        .font(.system(size: 12))
                        .foregroundStyle(DashboardPalette.secondaryText)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .background(DashboardPalette.card)
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .stroke(DashboardPalette.border, lineWidth: 1)
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(recentMatches.enumerated()), id: \.element.id) { index, match in
                        Button {
                            router.openMatchResult(match)
                        } label: {
                            DashboardMatchRow(match: match)
                        }
                        .buttonStyle(.plain)

                        if index < recentMatches.count - 1 {
                            Rectangle()
                                .fill(DashboardPalette.border)
                                .frame(height: 1)
                                .padding(.leading, 68)
                        }
                    }
                }
                .background(DashboardPalette.card)
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .stroke(DashboardPalette.border, lineWidth: 1)
                )
                .shadow(color: DashboardPalette.cardShadow, radius: 11, x: 0, y: 7)
            }
        }
        .padding(.top, 4)
    }
}

// MARK: - Private Subcomponents

private struct DashboardHeaderButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(DashboardPalette.primaryText)
                .frame(width: 38, height: 38)
                .background(DashboardPalette.headerButtonBg)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(DashboardPalette.border.opacity(0.8), lineWidth: 1)
                )
                .shadow(color: DashboardPalette.headerButtonShadow, radius: 4, x: 0, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

private struct DashboardPlayerAvatar: View {
    let player: Player
    let isActive: Bool

    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: DashboardPalette.gradient(for: player.colorIndex),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 45, height: 45)
                    .overlay(Circle().stroke(DashboardPalette.card, lineWidth: 2))
                    .overlay(
                        Circle()
                            .stroke(DashboardPalette.border, lineWidth: 1)
                            .padding(-1)
                    )
                    .shadow(color: DashboardPalette.primaryText.opacity(0.12), radius: 4, x: 0, y: 3)

                Text(player.initial)
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(.white)
            }
            .opacity(isActive ? 1.0 : 0.55)

            Text(player.name)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DashboardPalette.primaryText)
                .lineLimit(1)

            HStack(spacing: 3) {
                Circle()
                    .fill(isActive ? DashboardPalette.activeGreen : DashboardPalette.chevronGray)
                    .frame(width: 5, height: 5)

                Text(isActive ? "Active" : "Away")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(DashboardPalette.secondaryText)
            }
        }
        .frame(width: 58)
    }
}

private struct DashboardStatColumn: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 17, weight: .bold))
                .tracking(-0.35)
                .foregroundStyle(DashboardPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(label)
                .font(.system(size: 10, weight: .regular))
                .foregroundStyle(DashboardPalette.secondaryText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
    }
}

private struct DashboardMatchRow: View {
    let match: LoggedMatch

    var body: some View {
        HStack(spacing: 11) {
            DashboardGameThumbnail(
                imageName: match.game.imageName ?? "",
                shortName: match.game.shortName,
                fallbackColor: match.game.color,
                size: 47
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(match.game.name)
                    .font(.system(size: 14, weight: .semibold))
                    .tracking(-0.15)
                    .foregroundStyle(DashboardPalette.primaryText)

                Text(match.date.formatted(.dateTime.month(.abbreviated).day()))
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(DashboardPalette.secondaryText)
            }

            Spacer()

            Text("\(match.winnerText) 👑")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(DashboardPalette.accentDark)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(DashboardPalette.badgeBackground)
                .clipShape(Capsule())

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DashboardPalette.rowChevronGray)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(DashboardPalette.card)
    }
}

private struct DashboardGameThumbnail: View {
    let imageName: String
    let shortName: String
    let fallbackColor: Color
    let size: CGFloat

    private var hasAsset: Bool {
        #if canImport(UIKit)
        return !imageName.isEmpty && UIImage(named: imageName) != nil
        #else
        return false
        #endif
    }

    var body: some View {
        Group {
            if hasAsset {
                Image(imageName)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    fallbackColor
                    Text(shortName)
                        .font(.system(size: size * 0.25, weight: .bold))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                        .padding(4)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(DashboardPalette.primaryText.opacity(0.09), lineWidth: 1)
        )
    }
}

#Preview {
    Dashboard()
        .environmentObject(AppRouter())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AppTabBar(selection: .constant(.home))
        }
}
