import Foundation

class StrokesGainedCalculator {
    static let shared = StrokesGainedCalculator()
    private let data: StrokesGainedData?

    private init() {
        self.data = StrokesGainedLoader.shared.data
    }

    func calculateSG(shot: Shot, benchmark: String = "Scratch") -> Double {
        guard let data = data else { return 0 }

        if shot.type == ShotType.fullShot && shot.lie_type == 0 { // Drive
            let endLie = endLieType(from: shot)
            let endDistance = shot.adjustedDistance
            
            guard let drivingData = data.driving[benchmark]?.distances else { return 0 }
            
            return interpolateWedge(distance: Double(endDistance), lie: endLie, in: drivingData)
        }

        // Strokes Gained = Strokes to hole from start - Strokes to hole from end - 1
        let startStrokes = strokesToHole(from: shot, benchmark: benchmark)
        let endStrokes = strokesToHoleAfter(shot: shot, benchmark: benchmark)

        return startStrokes - endStrokes - 1
    }

    private func strokesToHole(from shot: Shot, benchmark: String) -> Double {
        guard let data = data else { return 0 }

        switch shot.type {
        case ShotType.fullShot where shot.lie_type == 0: // Drive
            return data.driving[benchmark]?.baseline_from_tee ?? 0

        case ShotType.fullShot, ShotType.approach:
            let distance = Double(shot.target_distance)
            let liePenalty = data.approach[benchmark]?.lie_penalties[lieTypeString(shot.lie_type)] ?? 0
            return interpolate(distance: distance, in: data.approach[benchmark]?.distances) + liePenalty
            
        case ShotType.chip:
            let totalFeet = Double(shot.chip_distance_to_green + shot.chip_distance_green_to_hole)
            let distanceInYards = totalFeet / 3.0
            let liePenalty = data.chipping[benchmark]?.lie_penalties[lieTypeString(shot.lie_type)] ?? 0
            return interpolate(distance: distanceInYards, in: data.chipping[benchmark]?.distances) + liePenalty

        case ShotType.wedge:
            let distance = Double(shot.target_distance)
            let liePenalty = data.wedge_shots[benchmark]?.lie_penalties[lieTypeString(shot.lie_type)] ?? 0
            return interpolate(distance: distance, in: data.wedge_shots[benchmark]?.distances) + liePenalty

        case ShotType.putt:
            let distance = Double(shot.target_distance) / 12.0 // Convert inches to feet
            return interpolate(distance: distance, in: data.putting[benchmark]?.distances)

        default:
            return 0
        }
    }

    private func strokesToHoleAfter(shot: Shot, benchmark: String) -> Double {
        guard let data = data else { return 0 }
        
        if shot.type == ShotType.putt || shot.type == ShotType.chip {
            let lateralMiss = Double(shot.result_side)
            let updownMiss = Double(shot.result_updown)
            let remainingDistance = sqrt(pow(lateralMiss, 2) + pow(updownMiss, 2))
            
            if remainingDistance == 0 { // Holed shot
                return 0
            }
            
            let remainingFeet = shot.type == ShotType.putt ? remainingDistance / 12.0 : remainingDistance
            
            if shot.type == ShotType.putt && remainingFeet <= 2.0 {
                return 1.0
            }
            
            return interpolate(distance: remainingFeet, in: data.putting[benchmark]?.distances)
            
        } else {
            // Calculate remaining distance using Pythagorean theorem for non-putting shots
            let lateralMiss = Double(shot.result_side)
            let distanceOffset = Double(shot.result_distance - shot.target_distance)
            let remainingYards = sqrt(pow(lateralMiss, 2) + pow(distanceOffset, 2))
            
            // If the shot is holed, the strokes remaining is 1 (a tap-in).
            if remainingYards == 0 {
                return 1.0
            }
            
            let remainingFeet = remainingYards * 3.0
            
            return interpolate(distance: remainingFeet, in: data.putting[benchmark]?.distances)
        }
    }
    
    private func lieTypeString(_ lieType: Int16) -> String {
        switch lieType {
        case LieType.tee, LieType.fairway:
            return "fairway"
        case LieType.rough:
            return "rough"
        case LieType.sand:
            return "bunker" // Based on `approach.lie_penalties`
        case LieType.penaltyArea:
            return "recovery"
        default:
            return "fairway"
        }
    }
    
    private func endLieType(from shot: Shot) -> String {
        guard let mapping = data?.driver_displacement_to_lie else { return "fairway" }
        
        let displacement = abs(shot.result_side)
        let sortedDisplacements = mapping.keys.compactMap { Double($0) }.sorted()
        
        for d in sortedDisplacements {
            if Double(displacement) <= d {
                let lie = mapping["\(Int(d))"] ?? "fairway"
                if lie == "rough" { return "light_rough" }
                return lie
            }
        }

        return "recovery"
    }

    private func interpolate(distance: Double, in data: [String: Double]?) -> Double {
        guard let data = data, !data.isEmpty else { return 0 }
        
        let sortedDistances = data.keys.compactMap { Double($0) }.sorted()
        
        if distance <= sortedDistances.first! {
            return data["\(Int(sortedDistances.first!))"]!
        }
        if distance >= sortedDistances.last! {
            return data["\(Int(sortedDistances.last!))"]!
        }
        
        var lowerBound = sortedDistances.first!
        var upperBound = sortedDistances.last!
        
        for d in sortedDistances {
            if d <= distance {
                lowerBound = d
            }
            if d >= distance {
                upperBound = d
                break
            }
        }
        
        if lowerBound == upperBound {
            return data["\(Int(lowerBound))"]!
        }
        
        let lowerValue = data["\(Int(lowerBound))"]!
        let upperValue = data["\(Int(upperBound))"]!
        
        let t = (distance - lowerBound) / (upperBound - lowerBound)
        return lowerValue + t * (upperValue - lowerValue)
    }

    private func interpolateWedge(distance: Double, lie: String, in data: [String: [String: Double]]?) -> Double {
        guard let data = data, !data.isEmpty else { return 0 }
        
        let sortedDistances = data.keys.compactMap { Double($0) }.sorted()
        
        if distance <= sortedDistances.first! {
            return data["\(Int(sortedDistances.first!))"]?[lie] ?? 0
        }
        if distance >= sortedDistances.last! {
            return data["\(Int(sortedDistances.last!))"]?[lie] ?? 0
        }
        
        var lowerBound = sortedDistances.first!
        var upperBound = sortedDistances.last!
        
        for d in sortedDistances {
            if d <= distance {
                lowerBound = d
            }
            if d >= distance {
                upperBound = d
                break
            }
        }
        
        if lowerBound == upperBound {
            return data["\(Int(lowerBound))"]?[lie] ?? 0
        }
        
        let lowerValue = data["\(Int(lowerBound))"]?[lie] ?? 0
        let upperValue = data["\(Int(upperBound))"]?[lie] ?? 0
        
        let t = (distance - lowerBound) / (upperBound - lowerBound)
        return lowerValue + t * (upperValue - lowerValue)
    }
}
