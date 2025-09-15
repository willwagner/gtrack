import Foundation
import CoreData
import SwiftUI // Added for Color

enum FilterLogic: String, CaseIterable, Identifiable {
    case and = "And"
    case or = "Or"
    var id: String { self.rawValue }
}

struct PlottableSeries: Identifiable {
    let id: String
    let name: String
    let shots: [Shot]
}

struct PlottablePoint: Identifiable {
    var id = UUID()
    let distance: Double
    let lateral: Double
    let seriesName: String
    let color: Color
}

struct SeriesStatistics {
    var avgDistance: Double = 0
    var avgLateral: Double = 0
    var lateralDispersionWidth: Double = 0
    var verticalDispersionHeight: Double = 0
    var coreShotCount: Int = 0
    var minLat: Double = 0
    var maxLat: Double = 0
    var minDist: Double = 0
    var maxDist: Double = 0
    var percentageMade: Double = 0
    var puttCount: Int = 0
    var wellStruckPercentage: Double = 0
    var averageSG: Double = 0.0
}

struct SeriesLegendInfo: Identifiable {
    let id: String
    let name: String
    let stats: SeriesStatistics
    let color: Color
    let isVisible: Bool
} 