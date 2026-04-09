// Triangulation.swift
// Bowyer-Watson Delaunay triangulation — replaces matplotlib.tri.Triangulation

import Foundation

// MARK: - Types

struct Triangle: Equatable {
    var a: Int, b: Int, c: Int
    // centroid
    func centroid(_ pts: [(Double, Double)]) -> (Double, Double) {
        let (ax, ay) = pts[a], (bx, by) = pts[b], (cx, cy) = pts[c]
        return ((ax + bx + cx) / 3, (ay + by + cy) / 3)
    }
}

// MARK: - Delaunay via Bowyer-Watson

struct Delaunay {
    let points: [(Double, Double)]
    let triangles: [Triangle]

    init(points: [(Double, Double)]) {
        self.points = points
        self.triangles = Delaunay.bowyerWatson(points)
    }

    /// Bowyer-Watson algorithm producing a Delaunay triangulation.
    private static func bowyerWatson(_ pts: [(Double, Double)]) -> [Triangle] {
        guard pts.count >= 3 else { return [] }

        // Super-triangle that contains all points
        var allPts = pts
        let n = pts.count
        let superA = n, superB = n + 1, superC = n + 2

        var minX = pts[0].0, maxX = pts[0].0
        var minY = pts[0].1, maxY = pts[0].1
        for p in pts {
            minX = min(minX, p.0); maxX = max(maxX, p.0)
            minY = min(minY, p.1); maxY = max(maxY, p.1)
        }
        let dx = maxX - minX, dy = maxY - minY
        let delta = max(dx, dy) * 10
        let midX = (minX + maxX) / 2, midY = (minY + maxY) / 2
        allPts.append((midX - delta * 3, midY - delta))
        allPts.append((midX, midY + delta * 3))
        allPts.append((midX + delta * 3, midY - delta))

        var tris: [Triangle] = [Triangle(a: superA, b: superB, c: superC)]

        for pIdx in 0..<n {
            let p = allPts[pIdx]
            var badTris: [Triangle] = []
            var polygon: [(Int, Int)] = []

            for tri in tris {
                if inCircumcircle(p, tri, allPts) {
                    badTris.append(tri)
                }
            }

            // Boundary polygon of bad triangles
            for tri in badTris {
                let edges = [(tri.a, tri.b), (tri.b, tri.c), (tri.c, tri.a)]
                for edge in edges {
                    let shared = badTris.contains(where: { other in
                        let oEdges = [(other.a, other.b), (other.b, other.c), (other.c, other.a)]
                        return other != tri && oEdges.contains(where: { sharesEdge($0, edge) })
                    })
                    if !shared { polygon.append(edge) }
                }
            }

            tris = tris.filter { !badTris.contains($0) }

            for edge in polygon {
                tris.append(Triangle(a: edge.0, b: edge.1, c: pIdx))
            }
        }

        // Remove triangles that share a vertex with the super-triangle
        tris = tris.filter { ![$0.a, $0.b, $0.c].contains(where: { $0 >= n }) }
        return tris
    }

    private static func inCircumcircle(_ p: (Double, Double), _ tri: Triangle,
                                       _ pts: [(Double, Double)]) -> Bool {
        let (ax, ay) = pts[tri.a]
        let (bx, by) = pts[tri.b]
        let (cx, cy) = pts[tri.c]
        let (px, py) = p

        let ax_ = ax - px, ay_ = ay - py
        let bx_ = bx - px, by_ = by - py
        let cx_ = cx - px, cy_ = cy - py

        let det = ax_ * (by_ * (cx_ * cx_ + cy_ * cy_) - cy_ * (bx_ * bx_ + by_ * by_))
                - ay_ * (bx_ * (cx_ * cx_ + cy_ * cy_) - cx_ * (bx_ * bx_ + by_ * by_))
                + (ax_ * ax_ + ay_ * ay_) * (bx_ * cy_ - by_ * cx_)
        return det > 0
    }

    private static func sharesEdge(_ e1: (Int, Int), _ e2: (Int, Int)) -> Bool {
        return (e1.0 == e2.0 && e1.1 == e2.1) || (e1.0 == e2.1 && e1.1 == e2.0)
    }

    /// Returns mask array: true = mask out (hide) triangle.
    /// Mirrors Python getMask: hide triangles whose centroid radius exceeds the limit.
    func getMask(iMask: Int, inverseMask: Bool, maskFunction: String) -> [Bool] {
        let tris = triangles
        guard !tris.isEmpty else { return [] }

        // For each triangle compute aggregate over its vertex coordinates
        var fmask: [Double] = tris.map { tri in
            let pts2 = [points[tri.a], points[tri.b], points[tri.c]]
            let xs = pts2.map { $0.0 }, ys = pts2.map { $0.1 }
            let cx = xs.reduce(0, +) / 3, cy = ys.reduce(0, +) / 3
            // aggregate of vertex positions
            switch maskFunction {
            case "Std":
                // Python: fmask = std_x^2 + std_y^2 = var_x + var_y
                let mx = xs.reduce(0, +) / 3, my = ys.reduce(0, +) / 3
                let vx = xs.reduce(0) { $0 + ($1 - mx) * ($1 - mx) } / 3
                let vy = ys.reduce(0) { $0 + ($1 - my) * ($1 - my) } / 3
                return vx + vy
            case "Mean":
                // Python: fmask = mean_x^2 + mean_y^2
                return cx * cx + cy * cy
            default:
                return cx * cx + cy * cy
            }
        }

        let minF = fmask.min() ?? 0, maxF = fmask.max() ?? 1
        let lim = val2Val(Double(100 - iMask), from: (0, 100), to: (minF, maxF))
        // hide when fmask > lim (inverseMask flips the comparison)
        return fmask.map { inverseMask ? ($0 <= lim) : ($0 > lim) }
    }
}

