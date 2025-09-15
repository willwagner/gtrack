import Foundation

struct StrokesGainedData: Codable {
    let driving: [String: DrivingData]
    let approach: [String: ApproachData]
    let chipping: [String: ChippingData]
    let putting: [String: PuttingData]
    let wedge_shots: [String: WedgeShotsData]
    let driver_displacement_to_lie: [String: String]
}

struct DrivingData: Codable {
    let baseline_from_tee: Double
    let distances: [String: [String: Double]]
    let lie_penalties: [String: Double]
}

struct ApproachData: Codable {
    let distances: [String: Double]
    let lie_penalties: [String: Double]
}

struct ChippingData: Codable {
    let distances: [String: Double]
    let lie_penalties: [String: Double]
}

struct PuttingData: Codable {
    let distances: [String: Double]
}

struct WedgeShotsData: Codable {
    let distances: [String: Double]
    let lie_penalties: [String: Double]
}
