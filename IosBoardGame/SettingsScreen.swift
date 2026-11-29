//
//  SettingsScreen.swift
//  TableTop Hub
//

import SwiftUI

// MARK: - Screen

struct SettingsScreen: View {
    @State private var darkMode = true
    @State private var placeholder: SettingsPlaceholder?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Settings")
                    .font(.system(size: 32, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 8)
                    .accessibilityAddTraits(.isHeader)

                SettingsSection("Library") {
                    SettingsRow(title: "Game library",
                                subtitle: "Manage campaigns and rulebooks",
                                action: { show(.gameLibrary) })
                }

                SettingsSection("Export") {
                    SettingsRow(title: "Export to CSV",
                                subtitle: "Save logs and history as a spreadsheet",
                                action: { show(.export) })
                }

                SettingsSection("Backup") {
                    SettingsRow(title: "Back up library",
                                subtitle: "Save your collection to a secure archive",
                                action: { show(.backup) })
                }

                SettingsSection("Display") {
                    SettingsToggleRow(title: "Dark mode",
                                      subtitle: "Switch between light and dark themes",
                                      isOn: $darkMode)

                    SettingsRow(title: "Font",
                                subtitle: "Choose the reading typeface",
                                value: "Arimo",
                                action: { show(.font) })

                    SettingsRow(title: "Text size",
                                subtitle: "Adjust reading comfort",
                                value: "Medium",
                                action: { show(.textSize) })
                }

                SettingsSection("About") {
                    SettingsValueRow(title: "Version", value: "Version unknown")
                    SettingsValueRow(title: "Authors", value: "Authors unknown")
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 24)
        }
        .background(Theme.background.ignoresSafeArea())
        .alert("Not implemented yet",
               isPresented: Binding(get: { placeholder != nil },
                                    set: { if !$0 { placeholder = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(placeholder?.message ?? "")
        }
    }

    private func show(_ placeholder: SettingsPlaceholder) {
        self.placeholder = placeholder
    }
}

// MARK: - Placeholders

private enum SettingsPlaceholder {
    case gameLibrary, export, backup, font, textSize

    var message: String {
        switch self {
        case .gameLibrary: return "Managing campaigns and rulebooks is not implemented yet."
        case .export: return "Exporting logs and history to CSV is not implemented yet."
        case .backup: return "Backing up your library is not implemented yet."
        case .font: return "Choosing a reading typeface is not implemented yet."
        case .textSize: return "Adjusting the text size is not implemented yet."
        }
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

private struct SettingsRow: View {
    let title: String
    let subtitle: String
    var value: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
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
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AppTabBar(selection: .constant(.home))
        }
}
