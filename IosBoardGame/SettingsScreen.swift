//
//  SettingsScreen.swift
//  TableTop Hub
//

import SwiftUI
import Foundation
import UniformTypeIdentifiers

// MARK: - Export Documents

struct CSVExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    var text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let string = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        text = string
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

struct JSONBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let raw = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        data = raw
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - Screen

struct SettingsScreen: View {
    @EnvironmentObject private var router: AppRouter
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var gameStore = GameStore.shared
    @ObservedObject private var playerStore = PlayerStore.shared
    @ObservedObject private var matchStore = MatchStore.shared

    @State private var showCSVExporter = false
    @State private var csvDocument = CSVExportDocument(text: "")
    @State private var showBackupExporter = false
    @State private var backupDocument = JSONBackupDocument(data: Data())
    @State private var showBackupImporter = false
    @State private var statusAlertTitle = ""
    @State private var statusAlertMessage = ""
    @State private var showStatusAlert = false
    @State private var showWalkthrough = false

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    private var currentProfileName: String {
        if let id = settings.currentUserID, let player = playerStore.player(id: id) {
            return player.name
        }
        return playerStore.players.first?.name ?? "None"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 14) {
                    Button { router.closeSettings() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Theme.card))
                            .shadow(color: Theme.shadow, radius: 8, y: 3)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back")

                    Text("Settings")
                        .font(.system(size: 32, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)

                    Spacer()
                }
                .padding(.top, 8)

                SettingsSection("Profile") {
                    Menu {
                        Picker("Active player", selection: $settings.currentUserID) {
                            ForEach(playerStore.players) { player in
                                Text(player.name).tag(Optional(player.id))
                            }
                        }
                    } label: {
                        SettingsRowLabel(
                            title: "Your player profile",
                            subtitle: "Used for Won / Lost filtering in History",
                            value: currentProfileName
                        )
                    }
                    .buttonStyle(.plain)
                }

                SettingsSection("Library") {
                    SettingsRow(title: "Game library",
                                subtitle: "\(gameStore.games.count) games & rulebooks",
                                action: { router.go(.rulebooks) })
                }

                SettingsSection("Export") {
                    SettingsRow(title: "Export to CSV",
                                subtitle: "Save \(matchStore.matches.count) logged matches as a spreadsheet",
                                action: prepareCSVExport)
                }

                SettingsSection("Backup") {
                    SettingsRow(title: "Back up library",
                                subtitle: "Export games, players, and matches as JSON",
                                action: prepareBackupExport)

                    SettingsRow(title: "Restore from backup",
                                subtitle: "Import a previously exported JSON backup",
                                action: { showBackupImporter = true })
                }

                SettingsSection("Audio") {
                    SettingsToggleRow(title: "Sound effects",
                                      subtitle: "Play audio when rolling dice",
                                      isOn: $settings.soundEffectsEnabled)
                }

                SettingsSection("Display") {
                    SettingsToggleRow(title: "Dark mode",
                                      subtitle: "Switch between light and dark appearance",
                                      isOn: $settings.darkMode)

                    Menu {
                        Picker("Font", selection: $settings.fontChoice) {
                            ForEach(AppFontChoice.allCases) { choice in
                                Text(choice.rawValue).tag(choice)
                            }
                        }
                    } label: {
                        SettingsRowLabel(title: "Font",
                                         subtitle: "Choose the reading typeface",
                                         value: settings.fontChoice.rawValue)
                    }
                    .buttonStyle(.plain)

                    Menu {
                        Picker("Text size", selection: $settings.textSize) {
                            ForEach(AppTextSize.allCases) { size in
                                Text(size.rawValue).tag(size)
                            }
                        }
                    } label: {
                        SettingsRowLabel(title: "Text size",
                                         subtitle: "Adjust reading comfort",
                                         value: settings.textSize.rawValue)
                    }
                    .buttonStyle(.plain)
                }

                SettingsSection("About") {
                    SettingsRow(title: "App walkthrough",
                                subtitle: "Watch a quick video tour of TableTop Hub",
                                action: { showWalkthrough = true })
                    SettingsValueRow(title: "Version", value: appVersion)
                    SettingsValueRow(title: "Authors", value: "TableTop Hub Team")
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 100)
        }
        .background(Theme.background.ignoresSafeArea())
        .fileExporter(
            isPresented: $showCSVExporter,
            document: csvDocument,
            contentType: .commaSeparatedText,
            defaultFilename: "TableTopHub-Matches"
        ) { result in
            if case .failure(let error) = result {
                presentStatus(title: "Export failed", message: error.localizedDescription)
            }
        }
        .fileExporter(
            isPresented: $showBackupExporter,
            document: backupDocument,
            contentType: .json,
            defaultFilename: "TableTopHub-Backup"
        ) { result in
            if case .failure(let error) = result {
                presentStatus(title: "Backup failed", message: error.localizedDescription)
            }
        }
        .fileImporter(
            isPresented: $showBackupImporter,
            allowedContentTypes: [.json]
        ) { result in
            handleBackupImport(result)
        }
        .alert(statusAlertTitle, isPresented: $showStatusAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(statusAlertMessage)
        }
        .sheet(isPresented: $showWalkthrough) {
            WalkthroughVideoSheet()
        }
    }

    private func prepareCSVExport() {
        csvDocument = CSVExportDocument(text: matchStore.exportCSV())
        showCSVExporter = true
    }

    private func prepareBackupExport() {
        let backup = LibraryBackup(
            exportedAt: Date(),
            games: gameStore.games,
            players: playerStore.players,
            matches: matchStore.matches.map(MatchRecord.init)
        )
        if let encoded = try? JSONCoding.encoder().encode(backup) {
            backupDocument = JSONBackupDocument(data: encoded)
            showBackupExporter = true
        }
    }

    private func handleBackupImport(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            presentStatus(title: "Restore failed", message: error.localizedDescription)
        case .success(let url):
            let granted = url.startAccessingSecurityScopedResource()
            defer { if granted { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let backup = try JSONCoding.decoder().decode(LibraryBackup.self, from: data)
                gameStore.replaceAll(backup.games)
                playerStore.replaceAll(backup.players)
                let gameMap = Dictionary(uniqueKeysWithValues: gameStore.games.map { ($0.id, $0) })
                let playerMap = Dictionary(uniqueKeysWithValues: playerStore.players.map { ($0.id, $0) })
                for existing in matchStore.matches {
                    try? matchStore.delete(id: existing.id)
                }
                for record in backup.matches.reversed() {
                    if let resolved = record.resolved(games: gameMap, players: playerMap) {
                        try? matchStore.save(resolved)
                    }
                }
                presentStatus(title: "Backup restored", message: "Loaded \(backup.games.count) games, \(backup.players.count) players, and \(backup.matches.count) matches.")
            } catch {
                presentStatus(title: "Restore failed", message: error.localizedDescription)
            }
        }
    }

    private func presentStatus(title: String, message: String) {
        statusAlertTitle = title
        statusAlertMessage = message
        showStatusAlert = true
    }
}

// MARK: - Section

private struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.system(size: 12, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(Theme.muted)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 12) {
                content
            }
        }
    }
}

// MARK: - Rows

private struct SettingsRowLabel: View {
    let title: String
    let subtitle: String
    var value: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(subtitle)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let value {
                Text(value)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.muted.opacity(0.8))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
        .background(SettingsCardBackground())
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct SettingsRow: View {
    let title: String
    let subtitle: String
    var value: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            SettingsRowLabel(title: title, subtitle: subtitle, value: value)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

private struct SettingsToggleRow: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(subtitle)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(Theme.accent)
                .accessibilityLabel(title)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
        .background(SettingsCardBackground())
    }
}

private struct SettingsValueRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 15))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
        .background(SettingsCardBackground())
        .accessibilityElement(children: .combine)
    }
}

private struct SettingsCardBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(Theme.card)
            .shadow(color: Theme.shadow, radius: 8, y: 3)
    }
}

// MARK: - Preview

#Preview {
    SettingsScreen()
        .environmentObject(AppRouter())
}
