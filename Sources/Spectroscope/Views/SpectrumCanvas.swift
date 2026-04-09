// SpectrumCanvas.swift
// SwiftUI Canvas rendering — replaces matplotlib scatter/tri plots

import SwiftUI

// MARK: - Single spectrum panel

struct SpectrumPanel: View {
    let vDataX: [Double]
    let vDataY: [Double]
    let vSize: [Double]
    let vColor: [Double]?
    let settings: SpectroSettings
    let title: String

    var body: some View {
        GeometryReader { geo in
            Canvas { ctx, size in
                drawSpectrum(ctx: ctx, size: size)
            }
            .overlay(alignment: .top) {
                if settings.showTitle {
                    Text(title)
                        .font(.system(size: 11))
                        .foregroundColor(.primary)
                }
            }
        }
    }

    // MARK: - Drawing

    private func drawSpectrum(ctx: GraphicsContext, size: CGSize) {
        guard !vDataX.isEmpty else { return }

        let (rX, rY, _) = rotateData(vDataX, vDataY)
        guard let norm = buildNorm(xs: rX, ys: rY) else { return }

        let alpha = settings.alpha
        let pts = zip(rX, rY).map { norm($0.0, $0.1) }

        switch settings.plotType {
        case .points:
            drawPoints(ctx: ctx, pts: pts, size: size, alpha: alpha)

        case .web:
            let triang = Delaunay(points: zip(rX, rY).map { ($0.0, $0.1) })
            drawPoints(ctx: ctx, pts: pts, size: size, alpha: alpha)
            drawTriangulationEdges(ctx: ctx, pts: pts, triang: triang, alpha: alpha)

        case .mosaic:
            let triang = Delaunay(points: zip(rX, rY).map { ($0.0, $0.1) })
            drawTripcolor(ctx: ctx, pts: pts, triang: triang, alpha: alpha)

        case .contour:
            let triang = Delaunay(points: zip(rX, rY).map { ($0.0, $0.1) })
            drawContour(ctx: ctx, pts: pts, triang: triang, alpha: alpha)
        }
    }

    // MARK: - Norm

    private func buildNorm(xs: [Double], ys: [Double]) -> ((Double, Double) -> CGPoint)? {
        guard let minX = xs.min(), let maxX = xs.max(),
              let minY = ys.min(), let maxY = ys.max() else { return nil }
        let rangeX = maxX - minX, rangeY = maxY - minY
        let pad: Double = 20
        return { (x, y) in
            let nx = rangeX > 0 ? (x - minX) / rangeX : 0.5
            let ny = rangeY > 0 ? 1 - (y - minY) / rangeY : 0.5
            return CGPoint(x: pad + nx * (500 - 2 * pad),
                           y: pad + ny * (500 - 2 * pad))
        }
    }

    // MARK: - Points

    private func drawPoints(ctx: GraphicsContext, pts: [CGPoint],
                            size: CGSize, alpha: Double) {
        let baseSize = CGFloat(100 * pow(2.0, settings.msize - 4))
        let colorVals = normalizedColors()

        for (i, pt) in pts.enumerated() {
            guard i < vDataX.count else { break }
            let s = markerSize(i: i, base: baseSize)
            let r = s.squareRoot() / 2
            let color = pointColor(i: i, vals: colorVals).opacity(alpha)
            let rect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
            let path = markerPath(style: settings.markStyle, rect: rect)
            ctx.fill(path, with: .color(color))
        }
    }

    private func markerPath(style: String, rect: CGRect) -> Path {
        switch style {
        case "h":  // hexagon
            return Path { p in
                let cx = rect.midX, cy = rect.midY, r = rect.width / 2
                for i in 0..<6 {
                    let angle = Double(i) * .pi / 3
                    let x = cx + r * CGFloat(cos(angle))
                    let y = cy + r * CGFloat(sin(angle))
                    if i == 0 { p.move(to: CGPoint(x: x, y: y)) }
                    else { p.addLine(to: CGPoint(x: x, y: y)) }
                }
                p.closeSubpath()
            }
        case "D":  // diamond
            return Path { p in
                let cx = rect.midX, cy = rect.midY, r = rect.width / 2
                p.move(to: CGPoint(x: cx, y: cy - r))
                p.addLine(to: CGPoint(x: cx + r, y: cy))
                p.addLine(to: CGPoint(x: cx, y: cy + r))
                p.addLine(to: CGPoint(x: cx - r, y: cy))
                p.closeSubpath()
            }
        case "*":  // star (5-pointed)
            return Path { p in
                let cx = rect.midX, cy = rect.midY, r = rect.width / 2
                let inner = r * 0.4
                for i in 0..<10 {
                    let angle = Double(i) * .pi / 5 - .pi / 2
                    let radius = i % 2 == 0 ? r : inner
                    let x = cx + CGFloat(radius * cos(angle))
                    let y = cy + CGFloat(radius * sin(angle))
                    if i == 0 { p.move(to: CGPoint(x: x, y: y)) }
                    else { p.addLine(to: CGPoint(x: x, y: y)) }
                }
                p.closeSubpath()
            }
        case ".":  // point (small circle)
            let small = CGRect(x: rect.midX - 1, y: rect.midY - 1, width: 2, height: 2)
            return Path(ellipseIn: small)
        case ",":  // pixel (1pt rect)
            let pixel = CGRect(x: rect.midX, y: rect.midY, width: 1, height: 1)
            return Path(pixel)
        case "None":
            return Path()
        default:  // "o" circle
            return Path(ellipseIn: rect)
        }
    }

    // MARK: - Triangulation Edges (Web)

    private func drawTriangulationEdges(ctx: GraphicsContext, pts: [CGPoint],
                                        triang: Delaunay, alpha: Double) {
        let mask = maskedTriangles(triang: triang)
        var path = Path()
        for (idx, tri) in triang.triangles.enumerated() {
            if mask[idx] { continue }
            let pa = pts[tri.a], pb = pts[tri.b], pc = pts[tri.c]
            path.move(to: pa); path.addLine(to: pb)
            path.move(to: pb); path.addLine(to: pc)
            path.move(to: pc); path.addLine(to: pa)
        }
        ctx.stroke(path, with: .color(.primary.opacity(alpha)), lineWidth: 0.5)
    }

    // MARK: - Mosaic (tripcolor)

    private func drawTripcolor(ctx: GraphicsContext, pts: [CGPoint],
                               triang: Delaunay, alpha: Double) {
        let colorVals = normalizedColors()
        let mask = maskedTriangles(triang: triang)
        for (idx, tri) in triang.triangles.enumerated() {
            if mask[idx] { continue }
            // average colour of the three vertices
            let cv = ([tri.a, tri.b, tri.c].compactMap { i -> Double? in
                guard i < colorVals.count else { return nil }
                return colorVals[i]
            }).reduce(0, +) / 3
            let color = colorForValue(cv, map: settings.cmap, reversed: settings.inverseColor).opacity(alpha)
            var path = Path()
            path.move(to: pts[tri.a])
            path.addLine(to: pts[tri.b])
            path.addLine(to: pts[tri.c])
            path.closeSubpath()
            ctx.fill(path, with: .color(color))
        }
    }

    // MARK: - Contour

    private func drawContour(ctx: GraphicsContext, pts: [CGPoint],
                             triang: Delaunay, alpha: Double) {
        guard let vals = vColor, !vals.isEmpty else { return }
        let minV = vals.min() ?? 0, maxV = vals.max() ?? 1
        guard maxV > minV else { return }
        let levels = 10
        let mask = maskedTriangles(triang: triang)

        for level in 0..<levels {
            let threshold = minV + Double(level) * (maxV - minV) / Double(levels)
            let t = Double(level) / Double(levels - 1)
            let color: Color
            if settings.useVectorColor {
                color = colorForValue(t, map: settings.cmap, reversed: settings.inverseColor).opacity(alpha)
            } else {
                color = Color.blue.opacity(alpha)
            }

            var path = Path()
            for (idx, tri) in triang.triangles.enumerated() {
                if mask[idx] { continue }
                let indices = [tri.a, tri.b, tri.c]
                let edges = [(0, 1), (1, 2), (2, 0)]
                var crossings: [CGPoint] = []
                for (ea, eb) in edges {
                    let ia = indices[ea], ib = indices[eb]
                    guard ia < vals.count, ib < vals.count else { continue }
                    let va = vals[ia], vb = vals[ib]
                    if (va <= threshold && vb > threshold) || (vb <= threshold && va > threshold) {
                        let f = CGFloat((threshold - va) / (vb - va))
                        let pa = pts[ia], pb = pts[ib]
                        crossings.append(CGPoint(x: pa.x + f * (pb.x - pa.x),
                                                  y: pa.y + f * (pb.y - pa.y)))
                    }
                }
                if crossings.count == 2 {
                    path.move(to: crossings[0])
                    path.addLine(to: crossings[1])
                }
            }
            ctx.stroke(path, with: .color(color), lineWidth: 1)
        }
    }

    // MARK: - Helpers

    private func normalizedColors() -> [Double] {
        guard let vals = vColor, !vals.isEmpty else { return [] }
        let mn = vals.min()!, mx = vals.max()!
        guard mx > mn else { return vals.map { _ in 0.5 } }
        return vals.map { ($0 - mn) / (mx - mn) }
    }

    private func pointColor(i: Int, vals: [Double]) -> Color {
        if settings.useVectorColor, i < vals.count {
            return colorForValue(vals[i], map: settings.cmap, reversed: settings.inverseColor)
        }
        return colorForValue(Double(i) / Double(max(1, vDataX.count - 1)),
                             map: settings.cmap, reversed: settings.inverseColor)
    }

    private func markerSize(i: Int, base: CGFloat) -> CGFloat {
        if settings.useVectorMarksize, i < vSize.count {
            let v = settings.inverseMarksize ? 1.0 / max(vSize[i], 1e-6) : vSize[i]
            return base * CGFloat(v)
        }
        return base
    }

    private func maskedTriangles(triang: Delaunay) -> [Bool] {
        if settings.useMask {
            return triang.getMask(iMask: settings.iMask,
                                  inverseMask: settings.inverseMask,
                                  maskFunction: settings.maskFunction)
        }
        return Array(repeating: false, count: triang.triangles.count)
    }
}

// MARK: - Multi-panel grid

struct SpectrumCanvas: View {
    @ObservedObject var model: SpectroModel

    var body: some View {
        let cols = gridCols(model.settings.numPlots)
        let rows = model.settings.numPlots / cols
        GeometryReader { geo in
            let w = geo.size.width / CGFloat(cols)
            let h = geo.size.height / CGFloat(rows)
            ForEach(0..<model.settings.numPlots, id: \.self) { i in
                let cIndex = model.settings.iSpectr + i
                panelFor(cIndex: cIndex)
                    .frame(width: w, height: h)
                    .offset(x: CGFloat(i % cols) * w, y: CGFloat(i / cols) * h)
            }
        }
        .id(model.renderTick)
    }

    @ViewBuilder
    private func panelFor(cIndex: Int) -> some View {
        if cIndex < model.data.vIndex.count {
            let spInd = model.data.vIndex[cIndex]
            let sVal  = model.data.vS[cIndex]
            let title = "\(spInd):\(String(format: "%.3f", sVal))"
            // vColor data is always available; useVectorColor in settings controls
            // whether it drives point colours vs contour levels.
            let vColor: [Double]? = model.vColor.isEmpty ? nil : model.vColor

            SpectrumPanel(
                vDataX:   model.data.vDataX[cIndex],
                vDataY:   model.data.vDataY[cIndex],
                vSize:    model.vSize,
                vColor:   vColor,
                settings: model.settings,
                title:    title
            )
            .background(Color.white)
        } else {
            Color.white
        }
    }

    private func gridCols(_ numPlots: Int) -> Int {
        switch numPlots { case 4: return 2; case 9: return 3; default: return 1 }
    }
}
