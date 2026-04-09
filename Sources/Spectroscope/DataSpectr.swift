// DataSpectr.swift
// Port of SpectrData.py — core spectrum computation using Accelerate/LAPACK

import Foundation
import Accelerate

// MARK: - Free Functions

/// Transforms a resistance matrix to Green's matrix (correlation matrix).
/// G = -(eL R eL) / 2
func mR2G(_ mR: [[Double]]) -> [[Double]] {
    let n = mR.count
    let d = 1.0 / Double(n)

    // eL = I - ones(n)/n  (centering matrix)
    // G = eL * mR * eL / (-2)
    // Step 1: flatten mR to column-major for BLAS
    var flat = Array(repeating: 0.0, count: n * n)
    for i in 0..<n { for j in 0..<n { flat[j * n + i] = mR[i][j] } }

    // eL*mR: subtract column means
    // eL * A: A_ij - (1/n)*sum_k(A_kj)
    // (eL * mR)_ij = mR_ij - (1/n)*sum_k mR_kj
    var eLR = flat
    for j in 0..<n {
        var colSum = 0.0
        for i in 0..<n { colSum += flat[j * n + i] }
        let mean = colSum * d
        for i in 0..<n { eLR[j * n + i] -= mean }
    }

    // (eLR)*eL: subtract row means of eLR
    // (eLR * eL)_ij = eLR_ij - (1/n)*sum_k eLR_ik
    var G = eLR
    for i in 0..<n {
        var rowSum = 0.0
        for j in 0..<n { rowSum += eLR[j * n + i] }
        let mean = rowSum * d
        for j in 0..<n { G[j * n + i] -= mean }
    }

    // divide by -2
    var result = Array(repeating: Array(repeating: 0.0, count: n), count: n)
    for i in 0..<n {
        for j in 0..<n {
            result[i][j] = G[j * n + i] / (-2.0)
        }
    }
    return result
}

/// Compute aggregate (variance, std, or mean) along columns of a 2D array.
func agregat(_ array: [[Double]], function: String = "Var") -> [Double] {
    guard !array.isEmpty else { return [] }
    let cols = array[0].count
    let rows = array.count
    return (0..<cols).map { j in
        let col = array.map { $0[j] }
        let mean = col.reduce(0, +) / Double(rows)
        switch function {
        case "Var":
            return col.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(rows)
        case "Std":
            let variance = col.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(rows)
            return variance.squareRoot()
        case "Mean":
            return mean
        default:
            return 0
        }
    }
}

/// Symmetric real eigenvalue decomposition using LAPACK dsyev.
/// Returns (eigenvalues ascending, eigenvectors as rows).
func symmetricEigh(_ matrix: [[Double]]) -> (values: [Double], vectors: [[Double]])? {
    let n = matrix.count
    guard n > 0 else { return ([], []) }

    // LAPACK uses column-major, symmetric: lower triangle input
    var a: [Double] = Array(repeating: 0.0, count: n * n)
    for i in 0..<n { for j in 0..<n { a[j * n + i] = matrix[i][j] } }

    var jobz: Int8 = Int8(UnicodeScalar("V").value)  // compute eigenvectors
    var uplo: Int8 = Int8(UnicodeScalar("L").value)  // lower triangle
    var N = Int32(n)
    var lda = Int32(n)
    var w = Array(repeating: 0.0, count: n)          // eigenvalues output
    var lwork = Int32(-1)
    var info = Int32(0)
    var workQuery = 0.0

    // Query optimal lwork
    dsyev_(&jobz, &uplo, &N, &a, &lda, &w, &workQuery, &lwork, &info)
    lwork = Int32(workQuery)
    var work = Array(repeating: 0.0, count: Int(lwork))

    // Compute
    dsyev_(&jobz, &uplo, &N, &a, &lda, &w, &work, &lwork, &info)
    guard info == 0 else { return nil }

    // Eigenvectors are columns of a (column-major) → rows of result
    var vectors: [[Double]] = Array(repeating: Array(repeating: 0.0, count: n), count: n)
    for i in 0..<n {
        for j in 0..<n {
            vectors[i][j] = a[i * n + j]  // eigenvector i, component j
        }
    }
    return (w, vectors)
}

// MARK: - DataSpectr

class DataSpectr {
    var baseSet: String
    var size: Int
    var distortion: Double
    var degree: Double
    var error: Double

    var vSet: [[Double]] = []
    var mR2: [[Double]] = []
    var mFunction: [[Double]] = []

    // Spectrum data
    var vIndex: [Int] = []
    var vS: [Double] = []
    var vDataX: [[Double]] = []
    var vDataY: [[Double]] = []
    var vDataZ: [[Double]] = []
    var numSp: Int = 0
    var numSp2: Int = 0
    var numZ: Int = 0

    /// Extract 2D projections from eigenspectrum.
    func spectr2Projections(sVal: [Double], mVector: [[Double]]) {
        vIndex = []; vS = []; vDataX = []; vDataY = []; vDataZ = []
        let numDims = sVal.count
        numSp = numDims - 1
        numSp2 = 0; numZ = 0
        var bDegen = false
        for i in 0..<(numDims - 1) {
            if bDegen { bDegen = false; continue }
            let sV = sVal[i]
            if abs(sV) < error { continue }
            if abs((sV - sVal[i + 1]) / sV) < error {
                vIndex.append(i)
                vDataX.append(mVector[i])
                vDataY.append(mVector[i + 1])
                vS.append(sV)
                numSp2 += 1
                bDegen = true
            } else {
                bDegen = false
                vDataZ.append(mVector[i])
                numZ += 1
                if i == numDims - 2 {
                    vDataZ.append(mVector[i + 1])
                    numZ += 1
                }
            }
        }
    }

    /// Apply perturbation to distance matrix.
    /// F(R²) = w·Rd + 1/Rd, where w = dist³/n², Rd = R²^degree
    func setFunction() {
        let sz = mR2.count
        let weight = pow(distortion, 3) / Double(size * size)
        var mRD = Array(repeating: Array(repeating: 0.0, count: sz), count: sz)
        for i in 0..<sz {
            for j in (i + 1)..<sz {
                let r2 = mR2[i][j]
                let rd = pow(r2, degree)
                let val = weight * rd + 1.0 / rd
                mRD[i][j] = val
                mRD[j][i] = val
            }
        }
        mFunction = mRD
    }

    /// Main computation pipeline: build function matrix → Green's matrix → eigendecomposition.
    func setSpectrData() {
        setFunction()
        let mG = mR2G(mFunction)
        guard let (sG, vG) = symmetricEigh(mG) else { return }
        spectr2Projections(sVal: sG, mVector: vG)
    }

    static func baseSets() -> [String] {
        return ["Hex", "Square", "6-star", "5-star", "4-star", "6-border", "4-border", "Circle"]
    }

    /// Generate coordinate points for the current base set.
    func setPoints() {
        switch baseSet {
        case "Hex":
            vSet = vSetHex(size: (size, size))
        case "Square":
            vSet = mSet2(size, size)
        case "6-star":
            vSet = mSetRegular(nPoints: 6, mult: size, div: size - 1, withZero: true)
        case "5-star":
            vSet = mSetRegular(nPoints: 5, mult: size, div: size - 1, withZero: true)
        case "4-star":
            vSet = mSetRegular(nPoints: 4, mult: size, div: size - 1, withZero: true)
        case "6-border":
            vSet = mSetRegular(nPoints: 6, r: Double(size), div: size - 2)
        case "4-border":
            vSet = mSetRegular(nPoints: 4, r: Double(size), div: size - 2)
        case "Circle":
            vSet = mSetRegular(nPoints: size, r: Double(size))
        default:
            vSet = []
        }
    }

    /// Full initialisation: generate points → distance matrix → spectrum.
    func setSpectr() {
        setPoints()
        mR2 = mSetToD2(vSet)
        setSpectrData()
    }

    init(baseSet: String = "Hex", size: Int = 4, distortion: Double = -0.04,
         degree: Double = 1.0, error: Double = 0.000001) {
        self.baseSet = baseSet
        self.size = size
        self.distortion = distortion
        self.degree = degree
        self.error = error
        setSpectr()
    }
}
