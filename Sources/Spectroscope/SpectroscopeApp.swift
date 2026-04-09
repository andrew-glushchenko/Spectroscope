// SpectroscopeApp.swift
// Application entry point — Spectroscope 2D (v0.40 Swift port)

import SwiftUI

@main
struct SpectroscopeApp: App {
    @StateObject private var model = SpectroModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
        .defaultSize(width: 900, height: 600)
    }
}
