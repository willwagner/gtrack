import Foundation
import CoreData

func calculateWellStruckPercentage(for shots: [Shot]) -> Double {
    guard !shots.isEmpty else { return 0 }
    let wellStruckCount = shots.filter { $0.outcome != ShotOutcome.mishit }.count
    return (Double(wellStruckCount) / Double(shots.count)) * 100
}

func calculateAverageStrokesGained(for shots: [Shot]) -> Double {
    guard !shots.isEmpty else { return 0 }
    let sgValues = shots.map { StrokesGainedCalculator.shared.calculateSG(shot: $0) }
    return sgValues.reduce(0, +) / Double(sgValues.count)
}

func calculateAverageDistance(for shots: [Shot]) -> Double {
    let validShots = shots.filter { $0.result_distance > 0 }
    guard !validShots.isEmpty else { return 0 }
    
    let cleanShots = removeOutliers(from: validShots)
    let distances = cleanShots.map { Double($0.result_distance) }
    return distances.reduce(0, +) / Double(distances.count)
}

func calculateMaxDistance(for shots: [Shot]) -> Double {
    let validShots = shots.filter { $0.result_distance > 0 }
    guard !validShots.isEmpty else { return 0 }
    
    let distances = validShots.map { Double($0.result_distance) }
    return distances.max() ?? 0
}

func calculateAverageMiss(for shots: [Shot]) -> Double {
    guard !shots.isEmpty else { return 0 }
    let sideMisses = shots.map { Double($0.result_side) }
    return sideMisses.reduce(0, +) / Double(sideMisses.count)
}

func calculateDispersion(for shots: [Shot]) -> Double {
    guard shots.count > 1 else { return 0 }
    let misses = shots.map { Double($0.result_side) }
    let mean = calculateAverageMiss(for: shots)
    let sumOfSquaredDifferences = misses.reduce(0) { $0 + ($1 - mean) * ($1 - mean) }
    return sqrt(sumOfSquaredDifferences / Double(misses.count - 1))
}

func removeOutliers(from shots: [Shot]) -> [Shot] {
    let distances = shots.map { Int($0.result_distance) }
    guard distances.count >= 4 else { return shots }
    
    let sortedDistances = distances.sorted()
    let q1Index = sortedDistances.count / 4
    let q3Index = (3 * sortedDistances.count) / 4
    
    let q1 = sortedDistances[q1Index]
    let q3 = sortedDistances[q3Index]
    let iqr = q3 - q1
    
    let lowerBound = q1 - Int(1.5 * Double(iqr))
    let upperBound = q3 + Int(1.5 * Double(iqr))
    
    return shots.filter { shot in
        let distance = Int(shot.result_distance)
        return distance >= lowerBound && distance <= upperBound
    }
}

func calculateAverage(for values: [Double]) -> Double {
    guard !values.isEmpty else { return 0.0 }
    return values.reduce(0, +) / Double(values.count)
}

func calculateStandardDeviation(for values: [Double]) -> Double {
    guard values.count > 1 else { return 0.0 }
    let mean = values.reduce(0, +) / Double(values.count)
    let sumOfSquaredDeviations = values.map { pow($0 - mean, 2) }.reduce(0, +)
    return sqrt(sumOfSquaredDeviations / Double(values.count - 1))
}

func binomialTest(successes: Int, trials: Int, p: Double = 0.5) -> Double {
    guard trials > 0 else { return 1.0 }
    let successes = Double(successes)
    let trials = Double(trials)
    
    var pValue = 0.0
    for k in 0...Int(trials) {
        let prob = combinations(n: trials, k: Double(k)) * pow(p, Double(k)) * pow(1 - p, trials - Double(k))
        
        let successesProb = combinations(n: trials, k: successes) * pow(p, successes) * pow(1 - p, trials - successes)

        if prob <= successesProb {
            pValue += prob
        }
    }
    return pValue
}

func combinations(n: Double, k: Double) -> Double {
    if k < 0 || k > n {
        return 0
    }
    if k == 0 || k == n {
        return 1
    }
    if k > n / 2 {
        return combinations(n: n, k: n - k)
    }
    
    var res = 1.0
    for i in 1...Int(k) {
        res = res * (n - Double(i) + 1) / Double(i)
    }
    return res
}

func calculateAdjustedDistance(distance: Double, elevation: Double) -> Double {
    // This is a simplified calculation. You may want to adjust the formula
    // based on more sophisticated models of ball flight.
    // For example, you might use a factor like 1.2 yards for every 1 yard of elevation change.
    return distance + elevation
}
