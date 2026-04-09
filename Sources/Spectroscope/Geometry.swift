// Geometry.swift
// Port of Geometry.py — geometric utilities for Spectroscope

import Foundation

// MARK: - General

/// Maps a value from one range to another (normalisation).
func val2Val(_ val: Double, from rangeFrom: (Double, Double), to rangeTo: (Double, Double)) -> Double {
    let relval = (val - rangeFrom.0) / (rangeFrom.1 - rangeFrom.0)
    return rangeTo.0 + relval * (rangeTo.1 - rangeTo.0)
}

/// Stabilises 2D data orientation relative to the point with maximum radius.
/// Returns (rotatedX, rotatedY, characteristicLength).
func rotateData(_ vDataX: [Double], _ vDataY: [Double]) -> ([Double], [Double], Double) {
    guard !vDataX.isEmpty else { return (vDataX, vDataY, 0) }
    let vR = zip(vDataX, vDataY).map { $0 * $0 + $1 * $1 }
    let ind = vR.indices.max(by: { vR[$0] < vR[$1] })!
    let cX = vDataX[ind], cY = vDataY[ind]
    let cL = (cX * cX + cY * cY).squareRoot()
    if cL == 0 { return (vDataX, vDataY, cL) }

    let sinFi: Double
    let cosFi: Double
    if cX * cY < 0 {
        sinFi = cX / cL; cosFi = -cY / cL
    } else {
        sinFi = cX / cL; cosFi = cY / cL
    }

    let rotX = vDataX.indices.map { cosFi * vDataX[$0] - sinFi * vDataY[$0] }
    let rotY = vDataX.indices.map { sinFi * vDataX[$0] + cosFi * vDataY[$0] }
    return (rotX, rotY, cL)
}

// MARK: - Distance

/// Squared distance between two points (any dimension).
func r2(_ p1: [Double], _ p2: [Double]) -> Double {
    zip(p1, p2).reduce(0) { acc, pair in acc + (pair.1 - pair.0) * (pair.1 - pair.0) }
}

/// Distance matrix (squared) from a set of coordinate points.
func mSetToD2(_ mSet: [[Double]], coeff: Double = 1.0) -> [[Double]] {
    let n = mSet.count
    var m = Array(repeating: Array(repeating: 0.0, count: n), count: n)
    for i in 0..<n {
        for j in 0..<n {
            m[i][j] = r2(mSet[i], mSet[j]) * coeff
        }
    }
    return m
}

/// Distance matrix with arbitrary degree exponent.
func mSetToD(_ mSet: [[Double]], coeff: Double = 1.0, degree: Double = 1.0) -> [[Double]] {
    let n = mSet.count
    var m = Array(repeating: Array(repeating: 0.0, count: n), count: n)
    for i in 0..<n {
        for j in 0..<n {
            m[i][j] = pow(r2(mSet[i], mSet[j]), degree / 2) * coeff
        }
    }
    return m
}

// MARK: - Coordinate Generators

/// Square lattice of (x, y) points.
func mSetSquare(_ length: Int) -> [[Double]] {
    var result: [[Double]] = []
    for d1 in 0..<length {
        for d2 in 0..<length {
            result.append([Double(d1), Double(d2)])
        }
    }
    return result
}

/// 2D rectangular lattice.
func mSet2(_ numRow: Int, _ numCol: Int = 1, aRow: Double = 1, aCol: Double = 1,
           dispRow: Double = 0, dispCol: Double = 0) -> [[Double]] {
    var result: [[Double]] = []
    for row in 0..<numRow {
        for col in 0..<numCol {
            result.append([Double(col) * aCol + dispCol * Double(row),
                           Double(row) * aRow + dispRow * Double(col)])
        }
    }
    return result
}

/// 3D rectangular lattice.
func mSet3(_ length1: Int, _ length2: Int = 1, _ length3: Int = 1) -> [[Double]] {
    var result: [[Double]] = []
    for x in 0..<length1 {
        for y in 0..<length2 {
            for z in 0..<length3 {
                result.append([Double(x), Double(y), Double(z)])
            }
        }
    }
    return result
}

/// Coordinates from two basis vectors.
func vSet2vect(_ ev1: [Double], _ ev2: [Double],
               d1: (Int, Int) = (-1, 1), d2: (Int, Int) = (-1, 1),
               withLimit: Bool = false) -> [[Double]] {
    var result: [[Double]] = []
    for n1 in d1.0...d1.1 {
        let x1 = ev1[0] * Double(n1), y1 = ev1[1] * Double(n1)
        for n2 in d2.0...d2.1 {
            if withLimit && abs(n1 - n2) > d1.1 { continue }
            let x2 = ev2[0] * Double(n2), y2 = ev2[1] * Double(n2)
            result.append([x1 + x2, y1 + y2])
        }
    }
    return result
}

/// Hexagonal lattice.
func vSetHex(r: Double = 1, size: (Int, Int) = (1, 1)) -> [[Double]] {
    let n1 = size.0 - 1, n2 = size.1 - 1
    let eSet = mSetRegular(nPoints: 3, r: r)
    return vSet2vect(eSet[0], eSet[1], d1: (-n1, n1), d2: (-n2, n2), withLimit: true)
}

/// Regular polygon coordinates (optionally with subdivided edges).
func mSetRegular(nPoints: Int = 3, r: Double = 1.0, cc: [Double] = [0, 0, 0],
                 mult: Int = 1, div: Int = 0, withZero: Bool = false,
                 accur: Int = 8) -> [[Double]] {
    var result: [[Double]] = []
    let xc = cc[0], yc = cc[1], zc = cc.count > 2 ? cc[2] : 0.0
    let fi = 2 * Double.pi / Double(nPoints)
    let scale = pow(10, Double(accur))

    var cFrom = cc
    var cTo = cc
    var cr = 0.0

    for m in 0..<mult {
        cr += r
        for i in 0...(nPoints) {
            let x = (xc + cr * cos(fi * Double(i)) * scale).rounded() / scale
            let y = (yc + cr * sin(fi * Double(i)) * scale).rounded() / scale
            cFrom = cTo
            cTo = [x, y, zc]
            if i != nPoints {
                result.append(cTo)
            }
            if m + 1 == mult && div > 0 && i > 0 {
                let dx = (cTo[0] - cFrom[0]) / Double(div + 1)
                let dy = (cTo[1] - cFrom[1]) / Double(div + 1)
                for j in 0..<div {
                    let xd = (cFrom[0] + Double(j + 1) * dx * scale).rounded() / scale
                    let yd = (cFrom[1] + Double(j + 1) * dy * scale).rounded() / scale
                    result.append([xd, yd, zc])
                }
            }
        }
    }

    if withZero { result.append(cc) }
    return result
}

/// Cross / plus pattern in 1D, 2D, or 3D.
func mSetCross(_ N: Int = 2, length: Double = 1.0, D: Int = 2) -> [[Double]] {
    var result: [[Double]] = []
    for i in 0..<N {
        result.append([Double(i) * length, 0, 0])
        if i == 0 { continue }
        result.append([Double(-i) * length, 0, 0])
        if D > 1 {
            result.append([0, Double(i) * length, 0])
            result.append([0, Double(-i) * length, 0])
        }
        if D > 2 {
            result.append([0, 0, Double(i) * length])
            result.append([0, 0, Double(-i) * length])
        }
    }
    return result
}

/// Square border points.
func mSetSquareBorder(_ size: Int = 1) -> [[Double]] {
    var result: [[Double]] = []
    for i in 0..<(size - 1) {
        result.append([0, Double(i)])
        result.append([Double(i), Double(size - 1)])
        result.append([Double(size - 1), Double(size - 1 - i)])
        result.append([Double(size - 1 - i), 0])
    }
    return result
}

/// Right-angle pattern.
func mSetAngle(_ N: Int = 1, a: Double = 1.0) -> [[Double]] {
    var result: [[Double]] = []
    for i in 0..<N {
        result.append([Double(i) * a, 0])
        if i == 0 { continue }
        result.append([0, Double(i) * a])
    }
    return result
}

/// Subdivide/multiply points between coordinate pairs.
func mDivideSet(_ mSet: [[Double]], N: Int = 2, mult: Int = 1, accur: Int = 8) -> [[Double]] {
    let scale = pow(10, Double(accur))
    var mForDiv = mSet
    for _ in 0..<mult {
        var mSetResult: [[Double]] = []
        func addUnique(_ p: [Double]) {
            if !mSetResult.contains(where: { zip($0, p).allSatisfy { $0.0 == $0.1 } }) {
                mSetResult.append(p)
            }
        }
        for cSet1 in mForDiv {
            addUnique(cSet1)
            for cSet2 in mForDiv {
                if cSet1 == cSet2 { continue }
                addUnique(cSet2)
                for i in 1..<N {
                    var cSet: [Double] = []
                    for k in 0..<cSet1.count {
                        let coord = ((cSet1[k] + Double(i) * (cSet2[k] - cSet1[k]) / Double(N)) * scale).rounded() / scale
                        cSet.append(coord)
                    }
                    addUnique(cSet)
                }
            }
        }
        mForDiv = mSetResult
    }
    return mForDiv
}

// MARK: - 1D Sequences

/// 1D uniform grid.
func mSetGrid1(_ N: Int, a: Double, offset: Double) -> [[Double]] {
    (0..<N).map { [Double($0) * a + offset] }
}

/// Fibonacci sequence coordinates.
func mSetFibo(_ N: Int) -> [[Double]] {
    var result: [[Double]] = [[1]]
    var fib2 = 0, fib1 = 1
    for _ in 1..<N {
        let fib = fib1 + fib2
        result.append([Double(fib)])
        fib2 = fib1; fib1 = fib
    }
    return result
}

// MARK: - Polyhedron Distance Matrices

/// Tetrahedron (4 vertices).
func mD2Tetrahedron(r: Double = 1.0) -> [[Double]] {
    let fi = 1.0 / 2.0.squareRoot()
    let coeff = r / (3.0 / 8.0).squareRoot() / 2
    let coords: [[Double]] = [[-1, 0, -fi], [1, 0, -fi], [0, -1, fi], [0, 1, fi]]
    return mSetToD2(coords, coeff: coeff)
}

/// Octahedron (6 vertices).
func mD2Octahedron(r: Double = 1.0) -> [[Double]] {
    let coords: [[Double]] = [[-1,0,0],[1,0,0],[0,-1,0],[0,1,0],[0,0,-1],[0,0,1]]
    return mSetToD2(coords, coeff: r)
}

/// Cube (8 vertices).
func mD2Cube(r: Double = 1.0) -> [[Double]] {
    let coeff = r / 3.0.squareRoot()
    let coords: [[Double]] = [[-1,-1,-1],[-1,-1,1],[-1,1,-1],[-1,1,1],
                               [1,-1,-1],[1,-1,1],[1,1,-1],[1,1,1]]
    return mSetToD2(coords, coeff: coeff)
}

/// Icosahedron (12 vertices).
func mD2Icosahedron(r: Double = 1.0) -> [[Double]] {
    let fi = (1.0 + 5.0.squareRoot()) / 2
    let coeff = r / (fi * 5.0.squareRoot()).squareRoot()
    let coords: [[Double]] = [[0,-1,-fi],[0,-1,fi],[0,1,-fi],[0,1,fi],
                               [-1,-fi,0],[-1,fi,0],[1,-fi,0],[1,fi,0],
                               [-fi,0,-1],[fi,0,-1],[-fi,0,1],[fi,0,1]]
    return mSetToD2(coords, coeff: coeff)
}

/// Dodecahedron (20 vertices).
func mD2Dodecahedron(r: Double = 1.0) -> [[Double]] {
    let fi = (1.0 + 5.0.squareRoot()) / 2
    let coeff = r / 3.0.squareRoot()
    let inv = 1.0 / fi
    let coords: [[Double]] = [
        [-1,-1,-1],[-1,-1,1],[-1,1,-1],[-1,1,1],[1,-1,-1],[1,-1,1],[1,1,-1],[1,1,1],
        [0,-inv,-fi],[0,-inv,fi],[0,inv,-fi],[0,inv,fi],
        [-inv,-fi,0],[-inv,fi,0],[inv,-fi,0],[inv,fi,0],
        [-fi,0,-inv],[-fi,0,inv],[fi,0,-inv],[fi,0,inv]
    ]
    return mSetToD2(coords, coeff: coeff)
}
