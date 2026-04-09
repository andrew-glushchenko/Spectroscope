// SpectroModel.swift
// Port of ShowSpectr from SpectrData.py — the observable view model.

import SwiftUI
import Combine

enum PlotType: String, CaseIterable, Codable {
    case points = "Points"
    case web    = "Web"
    case mosaic = "Mosaic"
    case contour = "Contour"
}

// MARK: - Codable settings (replaces dictDefaultValues / Spectr2Dict)

struct SpectroSettings: Codable {
    var baseSet: String    = "Hex"
    var size: Int          = 10
    var sizeRange: [Int]   = [2, 30]
    var error: Double      = 0.000002

    var distortion: Double       = -2.0
    var distortionRange: [Double] = [-2.0, 2.0]
    var degree: Double           = 1.0
    var degreeRange: [Double]    = [0.01, 2.01]

    var iSpectr: Int   = 0
    var iColor: Int    = 0
    var iMarksize: Int = 0

    var numPlots: Int      = 1
    var plotType: PlotType = .points
    var showTitle: Bool    = false

    var useMask: Bool      = false
    var iMask: Int         = 0
    var inverseMask: Bool  = false
    var maskFunction: String = "Std"

    var cmap: String         = "hsv"
    var inverseColor: Bool   = false
    var useVectorColor: Bool = false
    var alpha: Double        = 0.5

    var msize: Double          = 2.0
    var markStyle: String      = "o"
    var useVectorMarksize: Bool = false
    var inverseMarksize: Bool  = false
    var marksizeRange: [Double] = [1, 10]
}

// MARK: - SpectroModel

class SpectroModel: ObservableObject {

    // MARK: Published settings (drives UI ↔ model)
    @Published var settings = SpectroSettings()

    // MARK: Computed spectrum data (read by views)
    @Published var renderTick: Int = 0   // incremented to trigger canvas redraw

    // Core data object
    private(set) var data: DataSpectr

    // Derived visualisation state
    private(set) var vSize: [Double] = []     // per-point marker size vector
    private(set) var vColor: [Double] = []    // per-point colour scalar vector

    // MARK: - Init

    init(settings: SpectroSettings = SpectroSettings()) {
        self.settings = settings
        self.data = DataSpectr(baseSet: settings.baseSet, size: settings.size,
                               distortion: settings.distortion, degree: settings.degree,
                               error: settings.error)
        postLoad()
    }

    // MARK: - Recompute

    private func recompute(regenPoints: Bool = false) {
        if regenPoints {
            data.baseSet = settings.baseSet
            data.size    = settings.size
            data.setSpectr()
        } else {
            data.distortion = settings.distortion
            data.degree     = settings.degree
            data.setSpectrData()
        }
        clampIndex()
        refreshColorVector()
        refreshSizeVector()
        renderTick += 1
    }

    private func postLoad() {
        clampIndex()
        refreshColorVector()
        refreshSizeVector()
        renderTick += 1
    }

    // MARK: - Index management

    func maxSpectrIndex() -> Int {
        let pages = max(1, data.numSp2 / settings.numPlots)
        return max(0, pages - 1 + (data.numSp2 % settings.numPlots > 0 ? 1 : 0) - 1)
    }

    private func clampIndex() {
        let maxIdx = max(0, data.numSp2 - settings.numPlots)
        if settings.iSpectr > maxIdx { settings.iSpectr = maxIdx }
        if settings.iSpectr < 0     { settings.iSpectr = 0 }
    }

    // MARK: - Colour vector

    func refreshColorVector() {
        let maxIdx = data.numZ - 1
        if maxIdx < 0 { vColor = []; return }
        if settings.iColor < 0 { settings.iColor = 0 }
        if settings.iColor > maxIdx { settings.iColor = maxIdx }
        vColor = data.vDataZ[settings.iColor]
    }

    // MARK: - Size vector

    func refreshSizeVector() {
        let maxIdx = data.numZ - 1
        if maxIdx < 0 { vSize = []; return }
        if settings.iMarksize < 0 { settings.iMarksize = 0 }
        if settings.iMarksize > maxIdx { settings.iMarksize = maxIdx }
        let vS = data.vDataZ[settings.iMarksize]
        let maxVal = vS.max() ?? 1
        vSize = vS.map { ($0 * $0) / (maxVal * maxVal) + 0.001 }
    }

    // MARK: - Control actions (called by UI)

    func changeBaseSet(_ val: String) {
        settings.baseSet = val
        recompute(regenPoints: true)
    }

    func changeSize(_ val: Int) {
        settings.size = val
        recompute(regenPoints: true)
    }

    func changeIndex(_ val: Int) {
        settings.iSpectr = val * settings.numPlots
        clampIndex()
        renderTick += 1
    }

    func changeDistortion(_ val: Double) {
        settings.distortion = val
        recompute()
    }

    func changeDegree(_ val: Double) {
        settings.degree = val
        recompute()
    }

    func setNumPlots(_ n: Int) {
        settings.numPlots = n
        clampIndex()
        renderTick += 1
    }

    func setPlotType(_ t: PlotType) {
        settings.plotType = t
        renderTick += 1
    }

    func setColorIndex(_ i: Int) {
        settings.iColor = i
        refreshColorVector()
        renderTick += 1
    }

    func setMarksizeIndex(_ i: Int) {
        settings.iMarksize = i
        refreshSizeVector()
        renderTick += 1
    }

    func setAlpha(_ v: Double) {
        settings.alpha = v
        renderTick += 1
    }

    func setCmap(_ name: String) {
        settings.cmap = name
        renderTick += 1
    }

    func toggleInverseColor(_ v: Bool) {
        settings.inverseColor = v
        renderTick += 1
    }

    func toggleUseVectorColor(_ v: Bool) {
        settings.useVectorColor = v
        renderTick += 1
    }

    func setMarkStyle(_ name: String) {
        settings.markStyle = markerStyles[name] ?? "o"
        renderTick += 1
    }

    func setMarksize(_ v: Double) {
        settings.msize = v
        renderTick += 1
    }

    func toggleUseVectorMarksize(_ v: Bool) {
        settings.useVectorMarksize = v
        renderTick += 1
    }

    func toggleInverseMarksize(_ v: Bool) {
        settings.inverseMarksize = v
        renderTick += 1
    }

    func setMaskIndex(_ i: Int) {
        settings.iMask = i
        renderTick += 1
    }

    func toggleUseMask(_ v: Bool) {
        settings.useMask = v
        renderTick += 1
    }

    func toggleInverseMask(_ v: Bool) {
        settings.inverseMask = v
        renderTick += 1
    }

    func setMaskFunction(_ s: String) {
        settings.maskFunction = s
        renderTick += 1
    }

    func toggleShowTitle(_ v: Bool) {
        settings.showTitle = v
        renderTick += 1
    }

    // MARK: - Serialisation

    func toSettings() -> SpectroSettings { settings }

    func load(from s: SpectroSettings) {
        settings = s
        data = DataSpectr(baseSet: s.baseSet, size: s.size,
                          distortion: s.distortion, degree: s.degree, error: s.error)
        postLoad()
    }

    func resetToDefaults() {
        load(from: SpectroSettings())
    }

    // MARK: - Spectrum info helpers

    var spectrumLabel: String {
        let lo = settings.iSpectr + 1
        if settings.numPlots > 1 {
            let hi = min(settings.iSpectr + settings.numPlots, data.numSp2)
            return "Index: \(lo)-\(hi)/\(data.numSp2)"
        }
        return "Index: \(lo)/\(data.numSp2)"
    }

    var orderLabel: String { "Order: \(settings.size), \(data.numSp + 1)" }

    var colorLabel: String { "Use: \(settings.iColor + 1)/\(data.numZ)" }

    var marksizeLabel: String { "Use: \(settings.iMarksize + 1)/\(data.numZ)" }
}
