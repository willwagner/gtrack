import Foundation
import CoreData

extension Shot {
    var adjustedDistance: Double {
        let actualDistance = Double(self.result_distance)
        let windSpeed = Double(self.target_wind_speed)
        // 0: Downwind, 1: Headwind, 2: Crosswind (L), 3: Crosswind (R)
        let windDirection = self.target_wind_direction
        let targetHeight = Double(self.target_height)

        var adjustedDistance = actualDistance
        
        // Adjust for wind
        if windDirection == 1 { // Headwind
            adjustedDistance += windSpeed * 2.0
        } else if windDirection == 0 { // Downwind
            adjustedDistance -= windSpeed * 1.0
        }
        
        // Adjust for elevation change
        adjustedDistance += targetHeight
        
        return adjustedDistance
    }

    static func calculateStats(for shots: [Shot], chartType: ChartType) -> (
        avgLateral: Double,
        avgDistance: Double,
        lateralDispersionWidth: Double,
        verticalDispersionHeight: Double,
        coreShotCount: Int,
        minLat: Double,
        maxLat: Double,
        minDist: Double,
        maxDist: Double
    ) {
        let useYards = chartType == .fullShot
        
        let validShots = removeOutliers(from: shots.filter { useYards ? $0.result_distance > 0 : true }, for: chartType)
        guard !validShots.isEmpty else {
            return (0, 0, 0, 0, 0, 0, 0, 0, 0)
        }

        // Determine which distance metric to use based on chart type
        let getDistance: (Shot) -> Double = { shot in
            switch chartType {
            case .fullShot:
                return shot.adjustedDistance
            case .putting:
                return Double(shot.result_updown) // Inches
            case .chipping, .wedge:
                return Double(shot.result_updown) // Feet
            }
        }
        
        let getLateral: (Shot) -> Double = { shot in
            switch chartType {
            case .fullShot:
                return Double(shot.result_side) // Yards
            case .putting:
                return Double(shot.result_side) // Inches
            case .chipping, .wedge:
                return Double(shot.result_side) // Feet
            }
        }

        // All non-outlier shots are now considered "core" shots.
        let coreShots = validShots

        guard !coreShots.isEmpty else {
            let avgLat = validShots.map(getLateral).reduce(0, +) / Double(validShots.count)
            let avgDist = validShots.map(getDistance).reduce(0, +) / Double(validShots.count)
            return (avgLat, avgDist, 0, 0, 0, 0, 0, 0, 0)
        }
        
        // Calculate the true arithmetic mean of the core shots.
        let coreAvgDistance = coreShots.map(getDistance).reduce(0, +) / Double(coreShots.count)
        let coreAvgLateral = coreShots.map(getLateral).reduce(0, +) / Double(coreShots.count)
        
        // Find the bounding box of the core shots
        let latitudes = coreShots.map(getLateral)
        let longitudes = coreShots.map(getDistance)
        
        guard let minLat = latitudes.min(), let maxLat = latitudes.max(), let minDist = longitudes.min(), let maxDist = longitudes.max() else {
            return (coreAvgLateral, coreAvgDistance, 0, 0, coreShots.count, 0, 0, 0, 0)
        }

        // Calculate the width and height from the padded bounding box.
        let padding: Double
        switch chartType {
        case .fullShot: padding = 3.0 // 3 yards
        case .putting: padding = 3.0 // 3 inches
        case .chipping, .wedge: padding = 1.0 // 1 foot
        }
        let paddedWidth = (maxLat - minLat) + (padding * 2)
        let paddedHeight = (maxDist - minDist) + (padding * 2)
        
        // To ensure the ellipse circumscribes the bounding box, we must scale the radii.
        // Scaling by sqrt(2) makes the ellipse pass through the corners of the box.
        let expansionFactor = sqrt(2.0)
        let ellipseWidth = paddedWidth * expansionFactor
        let ellipseHeight = paddedHeight * expansionFactor
        
        return (coreAvgLateral, coreAvgDistance, ellipseWidth, ellipseHeight, coreShots.count, minLat, maxLat, minDist, maxDist)
    }

    /**
     Removes outliers from a collection of shots based on their result distance.
     This function calculates the interquartile range (IQR) of the shot distances and filters out any shots
     that fall outside 1.5 times the IQR from the first and third quartiles. This is a common statistical
     method for removing extreme values that might skew the data.
     - Parameter shots: An array of 'Shot' objects.
     - Returns: An array of 'Shot' objects with outliers removed.
     */
    private static func removeOutliers(from shots: [Shot], for chartType: ChartType) -> [Shot] {
        let getDistance: (Shot) -> Double
        let minIqr: Double

        switch chartType {
        case .fullShot:
            getDistance = { Double($0.result_distance) }
            minIqr = 5.0 // 5 yards
        case .putting:
            getDistance = { Double(sqrt(pow(Double($0.result_side), 2) + pow(Double($0.result_updown), 2))) }
            minIqr = 12.0 // 12 inches
        case .chipping, .wedge:
            getDistance = { Double(sqrt(pow(Double($0.result_side), 2) + pow(Double($0.result_updown), 2))) }
            minIqr = 3.0 // 3 feet
        }

        let distances = shots.map(getDistance).sorted()
        guard distances.count >= 4 else { return shots }

        let q1Index = distances.count / 4
        let q3Index = (3 * distances.count) / 4
        let q1 = distances[q1Index]
        let q3 = distances[q3Index]
        let iqr = max(q3 - q1, minIqr)

        let lowerBound = q1 - (1.5 * iqr)
        let upperBound = q3 + (1.5 * iqr)

        return shots.filter {
            let distance = getDistance($0)
            return distance >= lowerBound && distance <= upperBound
        }
    }
    
    private static func standardDeviation(for values: [Double]) -> Double {
        let n = Double(values.count)
        guard n > 1 else { return 0 }
        
        let mean = values.reduce(0, +) / n
        let sumOfSquaredDiffs = values.map { pow($0 - mean, 2) }.reduce(0, +)
        return sqrt(sumOfSquaredDiffs / (n - 1))
    }
}
