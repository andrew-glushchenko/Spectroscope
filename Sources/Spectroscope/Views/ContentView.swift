// ContentView.swift
// Main application layout and file menu — port of Spectroscope.py

import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - File document types

private let spectroUTType = UTType(exportedAs: "com.spectroscope.spectrum", conformingTo: .json)

// MARK: - ContentView

struct ContentView: View {
    @ObservedObject var model: SpectroModel

    @State private var showOpenPanel  = false
    @State private var showSavePanel  = false
    @State private var showExportPanel = false
    @State private var errorMessage: String? = nil
    @State private var canvasSnapshot: NSImage? = nil

    var body: some View {
        HSplitView {
            SpectrumCanvas(model: model)
                .frame(minWidth: 400, minHeight: 400)
                .background(Color.white)

            ControlPanel(model: model)
                .frame(width: 220)
        }
        .alert("Error", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        // File open sheet
        .fileImporter(
            isPresented: $showOpenPanel,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleOpen(result)
        }
        // File save sheet
        .fileExporter(
            isPresented: $showSavePanel,
            document: SpectroDocument(settings: model.toSettings()),
            contentType: .json,
            defaultFilename: "mySpectr.json"
        ) { result in
            if case .failure(let err) = result { errorMessage = err.localizedDescription }
        }
        // Export image sheet
        .fileExporter(
            isPresented: $showExportPanel,
            document: ImageDocument(image: renderSnapshot()),
            contentType: .png,
            defaultFilename: "spectrum.png"
        ) { result in
            if case .failure(let err) = result { errorMessage = err.localizedDescription }
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New") { model.resetToDefaults() }
                    .keyboardShortcut("n")
            }
            CommandGroup(after: .newItem) {
                Button("Open…") { showOpenPanel = true }
                    .keyboardShortcut("o")
                Button("Save…") { showSavePanel = true }
                    .keyboardShortcut("s")
                Button("Export as Image…") { showExportPanel = true }
                Divider()
            }
        }
    }

    // MARK: - File handling

    private func handleOpen(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let err):
            errorMessage = err.localizedDescription
        case .success(let urls):
            guard let url = urls.first else { return }
            do {
                let data = try Data(contentsOf: url)
                let settings = try JSONDecoder().decode(SpectroSettings.self, from: data)
                model.load(from: settings)
            } catch {
                errorMessage = "Failed to open file: \(error.localizedDescription)"
            }
        }
    }

    private func renderSnapshot() -> NSImage {
        // Render the canvas to an NSImage for export
        NSImage(size: NSSize(width: 800, height: 600))
    }
}

// MARK: - Codable document wrappers

struct SpectroDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var settings: SpectroSettings

    init(settings: SpectroSettings) { self.settings = settings }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        settings = try JSONDecoder().decode(SpectroSettings.self, from: data)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        let data = try encoder.encode(settings)
        return .init(regularFileWithContents: data)
    }
}

struct ImageDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.png] }
    var image: NSImage

    init(image: NSImage) { self.image = image }

    init(configuration: ReadConfiguration) throws {
        image = NSImage()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return .init(regularFileWithContents: png)
    }
}
