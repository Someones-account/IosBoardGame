//
//  AppShell.swift
//  TableTop Hub
//

import SwiftUI
import Combine

// MARK: - Routes

enum AppTab: String, CaseIterable {
    case home = "Home", history = "History", log = "Log", rulebooks = "Rulebooks"

    var icon: String {
        switch self {
        case .home: return "house"
        case .history: return "clock.arrow.circlepath"
        case .log: return "doc.text"
        case .rulebooks: return "book"
        }
    }
}

struct SessionDraft: Equatable {
    var game: Game
    var players: [Player]
}

final class AppRouter: ObservableObject {
    enum Overlay: Equatable {
        case settings
        case matchmaker
        case result(LoggedMatch)
    }

    @Published var selected: AppTab = .home
    @Published private(set) var overlay: Overlay?
    @Published var editingMatch: LoggedMatch?
    @Published var showsDiceRoller = false
    @Published var sessionDraft: SessionDraft?

    func go(_ tab: AppTab) {
        selected = tab
        overlay = nil
    }

    func startSession(game: Game, players: [Player]) {
        sessionDraft = SessionDraft(game: game, players: players)
        selected = .log
        overlay = nil
    }

    func openSettings() {
        overlay = .settings
    }

    func closeSettings() {
        if case .settings = overlay { overlay = nil }
    }

    func openMatchmaker() {
        overlay = .matchmaker
    }

    func openMatchResult(_ match: LoggedMatch) {
        overlay = .result(match)
    }

    func openEditMatch(_ match: LoggedMatch) {
        editingMatch = match
    }

    func closeMatchmaker() {
        if case .matchmaker = overlay { overlay = nil }
    }

    func closeMatchResult() {
        if case .result = overlay { overlay = nil }
    }

    func openDiceRoller() {
        overlay = nil
        showsDiceRoller = true
    }

    func closeDiceRoller() {
        showsDiceRoller = false
    }
}

// MARK: - Root

struct RootView: View {
    @StateObject private var router = AppRouter()

    var body: some View {
        ZStack {
            ZStack {
                page(.home) { Dashboard(tab: $router.selected) }
                page(.history) { MatchHistoryScreen() }
                page(.log) { MatchLoggerScreen() }
                page(.rulebooks) { RulebooksScreen() }
            }
            .allowsHitTesting(router.overlay == nil)
            .accessibilityHidden(router.overlay != nil)

            ZStack {
                switch router.overlay {
                case .settings:
                    SettingsScreen()
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                case .matchmaker:
                    MatchmakerScreen()
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                case .result(let match):
                    MatchResultScreen(match: match)
                        .id(match.id)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                case nil:
                    EmptyView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(router.overlay != nil)
            .animation(.easeOut(duration: 0.2), value: router.overlay)
        }
        .background(Theme.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AppTabBar(
                selection: Binding(
                    get: { router.selected },
                    set: { router.go($0) }
                )
            ) {
                router.openDiceRoller()
            }
        }
        .environmentObject(router)
        .fullScreenCover(isPresented: $router.showsDiceRoller) {
            DiceRollerScreen()
        }
        .sheet(item: $router.editingMatch) { match in
            EditMatchSheet(match: match)
        }
    }

    private func page<Content: View>(_ tab: AppTab, @ViewBuilder content: () -> Content) -> some View {
        let isSelected = router.selected == tab
        return content()
            .opacity(isSelected ? 1 : 0)
            .allowsHitTesting(isSelected)
            .accessibilityHidden(!isSelected)
    }
}

// MARK: - Screen 8: Rulebooks & Game Library

struct RulebooksScreen: View {
    @ObservedObject private var gameStore = GameStore.shared
    @State private var searchText = ""
    @State private var selectedGame: Game?
    @State private var showAddGameSheet = false
    @State private var showWalkthrough = false

    private var filteredGames: [Game] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return gameStore.games }
        return gameStore.games.filter {
            $0.name.lowercased().contains(q) || $0.rulesSummary.lowercased().contains(q)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Rulebooks")
                    .font(.system(size: 32, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)

                Spacer()

                Button {
                    showAddGameSheet = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Theme.accent))
                        .shadow(color: Theme.accent.opacity(0.28), radius: 6, y: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add game")
            }
            .padding(.top, 8)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                TextField("Search games or rules", text: $searchText)
                    .font(.system(size: 16))
                    .autocorrectionDisabled()
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted)
                    }
                    .accessibilityLabel("Clear search")
                }
            }
            .modifier(FieldBackground())

            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    Button {
                        showWalkthrough = true
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 52, height: 52)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.accent))

                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("App Walkthrough")
                                        .font(.system(size: 17, weight: .bold))
                                        .foregroundStyle(Theme.ink)
                                    Spacer()
                                    Text("Video")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(Theme.badgeText)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(Theme.badgeBg))
                                }

                                Text("Watch a quick tour of Dashboard, Logger, Dice Roller, and Brackets.")
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(Theme.muted)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }

                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Theme.muted.opacity(0.75))
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.card))
                        .shadow(color: Theme.shadow, radius: 8, y: 3)
                    }
                    .buttonStyle(.plain)

                    ForEach(filteredGames) { game in
                        Button {
                            selectedGame = game
                        } label: {
                            HStack(spacing: 14) {
                                Text(game.shortName)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 52, height: 52)
                                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(game.color))

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(game.name)
                                            .font(.system(size: 17, weight: .bold))
                                            .foregroundStyle(Theme.ink)
                                        Spacer()
                                        Text("\(game.minPlayers)–\(game.maxPlayers) players")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(Theme.muted)
                                    }

                                    Text(game.rulesSummary.isEmpty ? "No quick reference added yet. Tap to add rules." : game.rulesSummary)
                                        .font(.system(size: 13.5))
                                        .foregroundStyle(Theme.muted)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                }

                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(Theme.muted.opacity(0.75))
                            }
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.card))
                            .shadow(color: Theme.shadow, radius: 8, y: 3)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.bottom, 100)
            }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.background.ignoresSafeArea())
        .sheet(item: $selectedGame) { game in
            GameRuleDetailSheet(game: game)
        }
        .sheet(isPresented: $showAddGameSheet) {
            AddGameSheet(store: gameStore) { _ in }
        }
        .sheet(isPresented: $showWalkthrough) {
            WalkthroughVideoSheet()
        }
    }
}

private struct GameRuleDetailSheet: View {
    let game: Game
    @ObservedObject private var gameStore = GameStore.shared
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var shortName: String = ""
    @State private var minPlayers: Int = 2
    @State private var maxPlayers: Int = 6
    @State private var rulesSummary: String = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Game Info") {
                    TextField("Game name", text: $name)
                    TextField("Badge label (max 5 chars)", text: $shortName)
                    Stepper("Min players: \(minPlayers)", value: $minPlayers, in: 1...12)
                    Stepper("Max players: \(maxPlayers)", value: $maxPlayers, in: minPlayers...20)
                }

                Section("Quick Reference & House Rules") {
                    TextEditor(text: $rulesSummary)
                        .frame(minHeight: 160)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
            .navigationTitle(game.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            var updated = game
                            updated.name = name
                            updated.shortName = shortName
                            updated.minPlayers = minPlayers
                            updated.maxPlayers = maxPlayers
                            updated.rulesSummary = rulesSummary
                            try gameStore.updateGame(updated)
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                }
            }
            .onAppear {
                name = game.name
                shortName = game.shortName
                minPlayers = game.minPlayers
                maxPlayers = game.maxPlayers
                rulesSummary = game.rulesSummary
            }
        }
    }
}

// MARK: - Tab bar

struct AppTabBar: View {
    @Binding var selection: AppTab
    var onDice: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 0) {
            item(.home)
            item(.history)
            Color.clear.frame(width: 76, height: 1)
            item(.log)
            item(.rulebooks)
        }
        .padding(.top, 10)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24)
                .fill(Theme.tabBar)
                .shadow(color: Theme.shadow, radius: 12, y: -4)
                .ignoresSafeArea(edges: .bottom)
        )
        .overlay(alignment: .top) {
            Button {
                onDice?()
            } label: {
                Image(systemName: "die.face.5")
                    .font(.system(size: 26))
                    .foregroundStyle(.white)
                    .frame(width: 62, height: 62)
                    .background(Circle().fill(Theme.accent))
                    .overlay(Circle().strokeBorder(Theme.background, lineWidth: 4))
                    .shadow(color: Theme.accent.opacity(0.35), radius: 10, y: 6)
            }
            .offset(y: -28)
            .accessibilityLabel("Dice Roller")        }
    }

    private func item(_ tab: AppTab) -> some View {
        Button { selection = tab } label: {
            VStack(spacing: 4) {
                Image(systemName: tab.icon).font(.system(size: 20))
                Text(tab.rawValue).font(.system(size: 10.5, weight: .semibold))
            }
            .foregroundStyle(selection == tab ? Theme.accent : Theme.muted)
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selection == tab ? .isSelected : [])
    }
}

#Preview {
    RootView()
}
