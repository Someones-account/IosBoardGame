//
//  AppShell.swift
//  TableTop Hub
//

import SwiftUI
import Combine

// MARK: - Routes

enum AppTab: String, CaseIterable {
    case home = "Home", history = "History", log = "Log", rulebooks = "Rulebooks", dice = "Dice"

    var icon: String {
        switch self {
        case .home: "house"
        case .history: "clock.arrow.circlepath"
        case .log: "doc.text"
        case .rulebooks: "book"
        case .dice: "die.face.5"
        }
    }
}

final class AppRouter: ObservableObject {
    @Published var selected: AppTab = .home
    @Published var showsSettings = false
    @Published var showsMatchmaker = false
    @Published var resultMatch: LoggedMatch?
    @Published var showsDiceRoller = false

    func go(_ tab: AppTab) {
        selected = tab
        closeOverlays()
    }

    func openSettings() {
        withAnimation(.easeOut(duration: 0.2)) {
            closeOtherOverlays(except: .settings)
            showsSettings = true
        }
    }

    func openMatchmaker() {
        withAnimation(.easeOut(duration: 0.2)) {
            closeOtherOverlays(except: .matchmaker)
            showsMatchmaker = true
        }
    }

    func openMatchResult(_ match: LoggedMatch) {
        withAnimation(.easeOut(duration: 0.2)) {
            closeOtherOverlays(except: .result)
            resultMatch = match
        }
    }

    func closeMatchmaker() {
        withAnimation(.easeOut(duration: 0.2)) { showsMatchmaker = false }
    }

    func closeMatchResult() {
        withAnimation(.easeOut(duration: 0.2)) { resultMatch = nil }
    }

    func openDiceRoller() {
        closeOverlays()
        showsDiceRoller = true
    }

    func closeDiceRoller() {
        showsDiceRoller = false
    }

    private enum Overlay: Equatable { case settings, matchmaker, result }

    private func closeOtherOverlays(except overlay: Overlay) {
        if overlay != .settings { showsSettings = false }
        if overlay != .matchmaker { showsMatchmaker = false }
        if overlay != .result { resultMatch = nil }
    }

    private func closeOverlays() {
        guard showsSettings || showsMatchmaker || resultMatch != nil else { return }
        withAnimation(.easeOut(duration: 0.18)) {
            showsSettings = false
            showsMatchmaker = false
            resultMatch = nil
        }
    }
}

// MARK: - Root

struct RootView: View {
    @StateObject private var router = AppRouter()

    var body: some View {
        ZStack {
            page(.home) { Dashboard(tab: $router.selected) }
            page(.history) { MatchHistoryScreen() }
            page(.log) { MatchLoggerScreen() }
            page(.rulebooks) { ComingSoonScreen(title: "Rulebooks") }
            page(.dice) { ComingSoonScreen(title: "Dice") }

            if router.showsSettings {
                SettingsScreen()
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                    .zIndex(1)
            }

            if router.showsMatchmaker {
                MatchmakerScreen()
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                    .zIndex(1)
            }

            if let match = router.resultMatch {
                MatchResultScreen(match: match)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                    .zIndex(1)
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AppTabBar(selection: $router.selected) {
                router.openDiceRoller()
            }
        }
        .environmentObject(router)
        .fullScreenCover(isPresented: $router.showsDiceRoller) {
            DiceRollerScreen()
        }
    }

    private func page<Content: View>(_ tab: AppTab, @ViewBuilder content: () -> Content) -> some View {
        let isSelected = router.selected == tab
            && !router.showsSettings
            && !router.showsMatchmaker
            && router.resultMatch == nil
        return content()
            .opacity(isSelected ? 1 : 0)
            .allowsHitTesting(isSelected)
            .accessibilityHidden(!isSelected)
    }
}

// MARK: - Screens

struct HomeScreen: View {
    @EnvironmentObject private var router: AppRouter

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                Text("TableTop Hub")
                    .font(.system(size: 32, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: 12)

                Button { router.openSettings() } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.card))
                        .shadow(color: Theme.shadow, radius: 8, y: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
            }
            .padding(.top, 8)

            Button { router.openMatchmaker() } label: {
                HStack(spacing: 14) {
                    Image(systemName: "trophy")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Theme.accent))

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Matchmaker")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(Theme.ink)
                        Text("Create a tournament bracket")
                            .font(.system(size: 13.5))
                            .foregroundStyle(Theme.muted)
                    }

                    Spacer(minLength: 8)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.muted.opacity(0.8))
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Theme.card)
                        .shadow(color: Theme.shadow, radius: 8, y: 3)
                )
                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)

            Spacer()
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.background.ignoresSafeArea())
    }
}

struct ComingSoonScreen: View {
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 32, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .padding(.top, 8)
                .accessibilityAddTraits(.isHeader)
            Text("This screen is not implemented yet.")
                .foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.background.ignoresSafeArea())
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
                if let onDice {
                    onDice()
                } else {
                    selection = .dice
                }
            } label: {
                Image(systemName: AppTab.dice.icon)
                    .font(.system(size: 26))
                    .foregroundStyle(.white)
                    .frame(width: 62, height: 62)
                    .background(Circle().fill(selection == .dice ? Color(hex: 0xA3442D) : Theme.accent))
                    .overlay(Circle().strokeBorder(Theme.background, lineWidth: 4))
                    .shadow(color: Theme.accent.opacity(0.35), radius: 10, y: 6)
            }
            .offset(y: -28)
            .accessibilityLabel("Dice")
            .accessibilityAddTraits(selection == .dice ? .isSelected : [])
        }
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
