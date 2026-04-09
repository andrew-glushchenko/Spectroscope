// ControlPanel.swift
// Port of ControlWidget from Spectroscope.py — all UI controls as SwiftUI

import SwiftUI
import AppKit

struct ControlPanel: View {
    @ObservedObject var model: SpectroModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                baseSection
                Divider()
                numPlotsSection
                Divider()
                plotTypeSection
                Divider()
                functionSection
                Divider()
                colorSection
                Divider()
                markerSection
                Divider()
                maskSection
            }
            .padding(10)
        }
        .frame(width: 220)
        .background(Color(NSColor.controlBackgroundColor))
    }

    // MARK: - Base (form, size, index)

    private var baseSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Base").foregroundColor(.blue).font(.headline)

            Picker("", selection: Binding(
                get: { model.settings.baseSet },
                set: { model.changeBaseSet($0) }
            )) {
                ForEach(DataSpectr.baseSets(), id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden()

            Text(model.orderLabel).font(.caption)

            LabeledSlider(
                label: model.orderLabel,
                value: Binding(
                    get: { Double(model.settings.size) },
                    set: { model.changeSize(Int($0)) }
                ),
                range: Double(model.settings.sizeRange[0])...Double(model.settings.sizeRange[1]),
                step: 1
            )

            Text("Index").foregroundColor(.black).font(.subheadline)
            Text(model.spectrumLabel).font(.caption)

            let maxIdx = max(0, model.data.numSp2 / model.settings.numPlots - 1)
            LabeledSlider(
                label: "",
                value: Binding(
                    get: { Double(model.settings.iSpectr / max(1, model.settings.numPlots)) },
                    set: { model.changeIndex(Int($0)) }
                ),
                range: 0...max(0, Double(maxIdx)),
                step: 1
            )
        }
    }

    // MARK: - Num Plots

    private var numPlotsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Num of plots").foregroundColor(.blue).font(.headline)
            HStack {
                ForEach([1, 4, 9], id: \.self) { n in
                    Button(action: { model.setNumPlots(n) }) {
                        Text("\(n)")
                            .padding(.horizontal, 8)
                            .background(model.settings.numPlots == n ? Color.accentColor : Color.gray.opacity(0.2))
                            .foregroundColor(model.settings.numPlots == n ? .white : .primary)
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Plot Type

    private var plotTypeSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Plot type").foregroundColor(.blue).font(.headline)
            HStack {
                Picker("", selection: Binding(
                    get: { model.settings.plotType },
                    set: { model.setPlotType($0) }
                )) {
                    ForEach(PlotType.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .labelsHidden()
                .pickerStyle(.menu)

                Toggle("Titles", isOn: Binding(
                    get: { model.settings.showTitle },
                    set: { model.toggleShowTitle($0) }
                ))
                .toggleStyle(.checkbox)
            }
        }
    }

    // MARK: - Function (distortion, degree)

    private var functionSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Function").foregroundColor(.blue).font(.headline)

            Text("Disturb: \(String(format: "%.3f", model.settings.distortion))").font(.caption)
            LabeledSlider(
                label: "",
                value: Binding(
                    get: {
                        val2Val(model.settings.distortion,
                                from: (model.settings.distortionRange[0], model.settings.distortionRange[1]),
                                to: (0, 100))
                    },
                    set: {
                        let v = val2Val($0, from: (0, 100),
                                       to: (model.settings.distortionRange[0], model.settings.distortionRange[1]))
                        model.changeDistortion(v)
                    }
                ),
                range: 0...100
            )

            Text("Degree: \(String(format: "%.2f", model.settings.degree))").font(.caption).foregroundColor(.black)
            LabeledSlider(
                label: "",
                value: Binding(
                    get: {
                        val2Val(model.settings.degree,
                                from: (model.settings.degreeRange[0], model.settings.degreeRange[1]),
                                to: (0, 100))
                    },
                    set: {
                        let v = val2Val($0, from: (0, 100),
                                       to: (model.settings.degreeRange[0], model.settings.degreeRange[1]))
                        model.changeDegree(v)
                    }
                ),
                range: 0...100
            )
        }
    }

    // MARK: - Color

    private var colorSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Color").foregroundColor(.blue).font(.headline)
                Toggle("Reverse", isOn: Binding(
                    get: { model.settings.inverseColor },
                    set: { model.toggleInverseColor($0) }
                ))
                .toggleStyle(.checkbox)
            }

            Text("Map: \(model.settings.cmap)").font(.caption)
            LabeledSlider(
                label: "",
                value: Binding(
                    get: {
                        let idx = availableColorMaps.firstIndex(of: model.settings.cmap) ?? 0
                        return Double(idx)
                    },
                    set: {
                        let i = max(0, min(Int($0), availableColorMaps.count - 1))
                        model.setCmap(availableColorMaps[i])
                    }
                ),
                range: 0...Double(availableColorMaps.count - 1),
                step: 1
            )

            Toggle(model.colorLabel, isOn: Binding(
                get: { model.settings.useVectorColor },
                set: { model.toggleUseVectorColor($0) }
            ))
            .toggleStyle(.checkbox)
            .font(.caption)

            let maxZ = max(0, model.data.numZ - 1)
            LabeledSlider(
                label: "",
                value: Binding(
                    get: { Double(model.settings.iColor) },
                    set: { model.setColorIndex(Int($0)) }
                ),
                range: 0...max(0, Double(maxZ)),
                step: 1
            )

            Text("Alpha: \(String(format: "%.2f", model.settings.alpha))").font(.caption)
            LabeledSlider(
                label: "",
                value: Binding(
                    get: { val2Val(model.settings.alpha, from: (0, 1), to: (0, 100)) },
                    set: { model.setAlpha(val2Val($0, from: (0, 100), to: (0, 1))) }
                ),
                range: 0...100
            )
        }
    }

    // MARK: - Markers

    private var markerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Markers").foregroundColor(.blue).font(.headline)

            Picker("", selection: Binding(
                get: {
                    markerStyles.first(where: { $0.value == model.settings.markStyle })?.key ?? "circle"
                },
                set: { model.setMarkStyle($0) }
            )) {
                ForEach(Array(markerStyles.keys).sorted(), id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden()
            .pickerStyle(.menu)

            Text("Size: \(String(format: "%.1f", model.settings.msize))").font(.caption)
            LabeledSlider(
                label: "",
                value: Binding(
                    get: { model.settings.msize },
                    set: { model.setMarksize($0) }
                ),
                range: Double(model.settings.marksizeRange[0])...Double(model.settings.marksizeRange[1])
            )

            Toggle(model.marksizeLabel, isOn: Binding(
                get: { model.settings.useVectorMarksize },
                set: { model.toggleUseVectorMarksize($0) }
            ))
            .toggleStyle(.checkbox)
            .font(.caption)

            let maxZ = max(0, model.data.numZ - 1)
            LabeledSlider(
                label: "",
                value: Binding(
                    get: { Double(model.settings.iMarksize) },
                    set: { model.setMarksizeIndex(Int($0)) }
                ),
                range: 0...max(0, Double(maxZ)),
                step: 1
            )

            Toggle("Reverse", isOn: Binding(
                get: { model.settings.inverseMarksize },
                set: { model.toggleInverseMarksize($0) }
            ))
            .toggleStyle(.checkbox)
        }
    }

    // MARK: - Mask

    private var maskSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Mask").foregroundColor(.blue).font(.headline)

            Picker("", selection: Binding(
                get: { model.settings.maskFunction },
                set: { model.setMaskFunction($0) }
            )) {
                ForEach(["Std", "Mean"], id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden()
            .pickerStyle(.menu)

            Toggle("Use: \(model.settings.iMask)", isOn: Binding(
                get: { model.settings.useMask },
                set: { model.toggleUseMask($0) }
            ))
            .toggleStyle(.checkbox)
            .font(.caption)

            LabeledSlider(
                label: "",
                value: Binding(
                    get: { Double(model.settings.iMask) },
                    set: { model.setMaskIndex(Int($0)) }
                ),
                range: 0...100,
                step: 1
            )

            Toggle("Inverse", isOn: Binding(
                get: { model.settings.inverseMask },
                set: { model.toggleInverseMask($0) }
            ))
            .toggleStyle(.checkbox)
        }
    }
}

// MARK: - Reusable slider

private struct LabeledSlider: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 0

    var body: some View {
        if step > 0 {
            Slider(value: $value, in: range, step: step)
        } else {
            Slider(value: $value, in: range)
        }
    }
}
