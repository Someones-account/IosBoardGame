//
//  MyApp.swift
//  TableTop Hub
//

import SwiftUI

@main
struct MyApp: App {
    @StateObject private var settings = AppSettings.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(settings.darkMode ? .dark : .light)
                .dynamicTypeSize(settings.textSize.dynamicTypeSize)
                .environment(\.font, settings.appFont)
                .environmentObject(settings)
        }
    }
}
