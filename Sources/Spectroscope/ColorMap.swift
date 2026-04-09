// ColorMap.swift
// Color map list and scalar → Color interpolation

import SwiftUI

// MARK: - Available Color Maps

let availableColorMaps: [String] = [
    "viridis", "inferno", "plasma", "magma",
    "Blues", "BuGn", "BuPu", "GnBu", "Greens", "Greys", "Oranges", "OrRd",
    "PuBu", "PuBuGn", "PuRd", "Purples", "RdPu", "Reds",
    "YlGn", "YlGnBu", "YlOrBr", "YlOrRd",
    "afmhot", "autumn", "bone", "cool", "copper", "gist_heat", "gray", "hot",
    "pink", "spring", "summer", "winter",
    "BrBG", "bwr", "coolwarm", "PiYG", "PRGn", "PuOr",
    "RdBu", "RdGy", "RdYlBu", "RdYlGn", "Spectral", "seismic",
    "Accent", "Dark2", "Paired", "Pastel1", "Pastel2", "Set1", "Set2", "Set3",
    "gist_earth", "terrain", "ocean", "gist_stern",
    "brg", "CMRmap", "cubehelix", "gnuplot", "gnuplot2", "gist_ncar",
    "nipy_spectral", "jet", "rainbow", "gist_rainbow", "hsv", "flag", "prism"
]

let markerStyles: [String: String] = [
    "circle": "o", "hexagon": "h", "diamond": "D",
    "star": "*", "point": ".", "pixel": ",", "nothing": "None"
]

// MARK: - Color Stops

private typealias Stop = (Double, Double, Double, Double)  // t, r, g, b

private let colorStops: [String: [Stop]] = [
    "viridis": [
        (0.0, 0.267, 0.004, 0.329), (0.25, 0.282, 0.341, 0.569),
        (0.5, 0.129, 0.565, 0.557), (0.75, 0.369, 0.788, 0.384),
        (1.0, 0.993, 0.906, 0.144)
    ],
    "inferno": [
        (0.0, 0.0, 0.0, 0.014), (0.25, 0.259, 0.032, 0.408),
        (0.5, 0.712, 0.211, 0.348), (0.75, 0.969, 0.624, 0.227),
        (1.0, 0.988, 1.0, 0.643)
    ],
    "plasma": [
        (0.0, 0.05, 0.03, 0.528), (0.25, 0.478, 0.014, 0.654),
        (0.5, 0.798, 0.186, 0.473), (0.75, 0.966, 0.462, 0.241),
        (1.0, 0.94, 0.975, 0.131)
    ],
    "magma": [
        (0.0, 0.0, 0.0, 0.016), (0.25, 0.247, 0.038, 0.420),
        (0.5, 0.700, 0.176, 0.401), (0.75, 0.965, 0.622, 0.502),
        (1.0, 0.988, 0.992, 0.749)
    ],
    "jet": [
        (0.0, 0.0, 0.0, 0.5), (0.125, 0.0, 0.0, 1.0),
        (0.375, 0.0, 1.0, 1.0), (0.625, 1.0, 1.0, 0.0),
        (0.875, 1.0, 0.0, 0.0), (1.0, 0.5, 0.0, 0.0)
    ],
    "hsv": [
        (0.0, 1.0, 0.0, 0.0), (1.0/6, 1.0, 1.0, 0.0),
        (2.0/6, 0.0, 1.0, 0.0), (3.0/6, 0.0, 1.0, 1.0),
        (4.0/6, 0.0, 0.0, 1.0), (5.0/6, 1.0, 0.0, 1.0),
        (1.0, 1.0, 0.0, 0.0)
    ],
    "rainbow": [
        (0.0, 0.5, 0.0, 1.0), (0.25, 0.0, 0.8, 1.0),
        (0.5, 0.0, 1.0, 0.0), (0.75, 1.0, 1.0, 0.0),
        (1.0, 1.0, 0.0, 0.0)
    ],
    "coolwarm": [
        (0.0, 0.229, 0.298, 0.753), (0.5, 0.865, 0.865, 0.865),
        (1.0, 0.706, 0.016, 0.149)
    ],
    "bwr": [
        (0.0, 0.0, 0.0, 1.0), (0.5, 1.0, 1.0, 1.0), (1.0, 1.0, 0.0, 0.0)
    ],
    "hot": [
        (0.0, 0.0, 0.0, 0.0), (0.33, 1.0, 0.0, 0.0),
        (0.67, 1.0, 1.0, 0.0), (1.0, 1.0, 1.0, 1.0)
    ],
    "cool": [
        (0.0, 0.0, 1.0, 1.0), (1.0, 1.0, 0.0, 1.0)
    ],
    "gray": [(0.0, 0.0, 0.0, 0.0), (1.0, 1.0, 1.0, 1.0)],
    "bone": [(0.0, 0.0, 0.0, 0.0), (0.5, 0.4, 0.4, 0.6), (1.0, 1.0, 1.0, 1.0)],
    "spring": [(0.0, 1.0, 0.0, 1.0), (1.0, 1.0, 1.0, 0.0)],
    "summer": [(0.0, 0.0, 0.5, 0.4), (1.0, 1.0, 1.0, 0.4)],
    "autumn": [(0.0, 1.0, 0.0, 0.0), (1.0, 1.0, 1.0, 0.0)],
    "winter": [(0.0, 0.0, 0.0, 1.0), (1.0, 0.0, 1.0, 0.5)],
    "copper": [(0.0, 0.0, 0.0, 0.0), (0.8, 1.0, 0.6, 0.4), (1.0, 1.0, 0.78, 0.5)],
    "pink": [(0.0, 0.12, 0.0, 0.0), (0.5, 0.85, 0.6, 0.6), (1.0, 1.0, 1.0, 1.0)],
    "Blues": [(0.0, 0.969, 0.984, 1.0), (0.5, 0.42, 0.682, 0.839), (1.0, 0.031, 0.188, 0.42)],
    "Reds": [(0.0, 1.0, 0.96, 0.94), (0.5, 0.988, 0.553, 0.349), (1.0, 0.403, 0.0, 0.051)],
    "Greens": [(0.0, 0.969, 0.988, 0.961), (0.5, 0.455, 0.769, 0.463), (1.0, 0.0, 0.267, 0.106)],
    "Greys": [(0.0, 1.0, 1.0, 1.0), (1.0, 0.0, 0.0, 0.0)],
    "seismic": [
        (0.0, 0.0, 0.0, 0.3), (0.25, 0.0, 0.0, 1.0),
        (0.5, 1.0, 1.0, 1.0), (0.75, 1.0, 0.0, 0.0), (1.0, 0.5, 0.0, 0.0)
    ],
    "Spectral": [
        (0.0, 0.62, 0.004, 0.259), (0.25, 0.957, 0.600, 0.300),
        (0.5, 1.0, 1.0, 0.749), (0.75, 0.4, 0.761, 0.647), (1.0, 0.369, 0.31, 0.635)
    ],
    "ocean": [
        (0.0, 0.0, 0.0, 0.5), (0.5, 0.0, 0.5, 0.5), (1.0, 0.0, 1.0, 0.0)
    ],
    "terrain": [
        (0.0, 0.2, 0.2, 0.6), (0.15, 0.0, 0.6, 1.0),
        (0.25, 0.0, 0.8, 0.4), (0.5, 0.5, 0.7, 0.3),
        (0.75, 0.9, 0.8, 0.6), (1.0, 1.0, 1.0, 1.0)
    ],
    "cubehelix": [
        (0.0, 0.0, 0.0, 0.0), (0.33, 0.1, 0.5, 0.6),
        (0.67, 0.9, 0.5, 0.4), (1.0, 1.0, 1.0, 1.0)
    ],
    "brg": [(0.0, 0.0, 0.0, 1.0), (0.5, 1.0, 0.0, 0.0), (1.0, 0.0, 1.0, 0.0)],
    "nipy_spectral": [
        (0.0, 0.0, 0.0, 0.0), (0.1, 0.5, 0.0, 0.6), (0.2, 0.0, 0.0, 1.0),
        (0.4, 0.0, 1.0, 1.0), (0.6, 0.0, 1.0, 0.0), (0.8, 1.0, 1.0, 0.0),
        (0.9, 1.0, 0.5, 0.0), (0.95, 1.0, 1.0, 1.0), (1.0, 0.9, 0.9, 0.9)
    ],
]

// Fallback for missing maps
private let defaultStops: [Stop] = [(0.0, 0.0, 0.0, 0.5), (1.0, 1.0, 1.0, 0.5)]

// MARK: - Interpolation

/// Maps a scalar value t ∈ [0,1] to a Color using the named color map.
/// If reversed is true the gradient is flipped.
func colorForValue(_ t: Double, map: String, reversed: Bool = false) -> Color {
    var t = max(0, min(1, t))
    if reversed { t = 1 - t }

    // Strip "_r" suffix if present (matplotlib convention)
    let mapName = map.hasSuffix("_r") ? String(map.dropLast(2)) : map
    let revFlag = map.hasSuffix("_r") ? !reversed : reversed

    var t2 = revFlag ? 1 - t : t
    t2 = max(0, min(1, t2))

    let stops = colorStops[mapName] ?? defaultStops
    if stops.count == 1 { return Color(red: stops[0].1, green: stops[0].2, blue: stops[0].3) }

    // Find surrounding stops
    var lo = stops[0], hi = stops[stops.count - 1]
    for i in 0..<(stops.count - 1) {
        if t2 >= stops[i].0 && t2 <= stops[i + 1].0 {
            lo = stops[i]; hi = stops[i + 1]; break
        }
    }

    let range = hi.0 - lo.0
    let f = range > 0 ? (t2 - lo.0) / range : 0.0
    return Color(
        red:   lo.1 + f * (hi.1 - lo.1),
        green: lo.2 + f * (hi.2 - lo.2),
        blue:  lo.3 + f * (hi.3 - lo.3)
    )
}
