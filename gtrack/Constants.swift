import Foundation

// MARK: - Shot Types
struct ShotType {
    static let fullShot: Int16 = 0
    static let approach: Int16 = 1
    static let chip: Int16 = 2
    static let putt: Int16 = 3
    static let wedge: Int16 = 4
    
    static func name(for type: Int16) -> String {
        switch type {
        case ShotType.fullShot: return "Full Shot"
        case ShotType.approach: return "Approach"
        case ShotType.chip: return "Chip"
        case ShotType.putt: return "Putt"
        case ShotType.wedge: return "Wedge"
        default: return "Unknown"
        }
    }
}

// MARK: - Shot Type Display Names (for UI)
struct ShotTypeDisplay {
    static let drive = "Drive"
    static let approach = "Approach"
    static let chip = "Chip"
    static let putt = "Putt"
    static let wedge = "Wedge"
    
    static func name(for type: Int16) -> String {
        switch type {
        case ShotType.fullShot: return drive
        case ShotType.approach: return approach
        case ShotType.chip: return chip
        case ShotType.putt: return putt
        case ShotType.wedge: return wedge
        default: return "Unknown"
        }
    }
}

// MARK: - Chart Types
struct ChartTypeValue {
    static let fullShot: Int16 = 0
    static let wedge: Int16 = 1
    static let chipping: Int16 = 2
    static let putting: Int16 = 3
    
    static func from(_ chartType: ChartType) -> Int16 {
        switch chartType {
        case .fullShot: return fullShot
        case .wedge: return wedge
        case .chipping: return chipping
        case .putting: return putting
        }
    }
    
    static func toChartType(_ value: Int16) -> ChartType {
        switch value {
        case fullShot: return .fullShot
        case wedge: return .wedge
        case chipping: return .chipping
        case putting: return .putting
        default: return .fullShot
        }
    }
}

// MARK: - Filter Logic
struct FilterLogicValue {
    static let and: Int16 = 0
    static let or: Int16 = 1
    
    static func from(_ filterLogic: FilterLogic) -> Int16 {
        switch filterLogic {
        case .and: return and
        case .or: return or
        }
    }
    
    static func toFilterLogic(_ value: Int16) -> FilterLogic {
        switch value {
        case and: return .and
        case or: return .or
        default: return .and
        }
    }
}

// MARK: - Custom Attribute Types
struct CustomAttributeType {
    static let number: Int16 = 0
    static let picker: Int16 = 1
    
    static func name(for type: Int16) -> String {
        switch type {
        case number: return "Number"
        case picker: return "Picker"
        default: return "Unknown"
        }
    }
}

// MARK: - Custom Attribute Helper Functions

extension CustomAttribute {
    /// Returns true if this custom attribute should be shown for the given shot type
    func isEnabledForShotType(_ shotType: Int16) -> Bool {
        // If no enabledShotTypes is set, default to showing for all shot types
        guard let enabledShotTypes = self.enabledShotTypes else {
            return true
        }
        
        // Parse the JSON string to get the array of enabled shot types
        guard let data = enabledShotTypes.data(using: .utf8),
              let shotTypesArray = try? JSONDecoder().decode([Int16].self, from: data) else {
            return true // Default to showing if parsing fails
        }
        
        return shotTypesArray.contains(shotType)
    }
}

// MARK: - Game Categories
struct GameCategory {
    static let casual = "Casual"
    static let tournament = "Tournament"
    static let rangeSession = "Range Session"
    static let puttingGreen = "Putting Green"
    static let chippingPractice = "Chipping Practice"
    static let wedgeSession = "Wedge Session"
    
    static let allCategories = [casual, tournament, rangeSession, puttingGreen, chippingPractice, wedgeSession]
    static let practiceCategories = [rangeSession, puttingGreen, chippingPractice, wedgeSession]
}

// MARK: - Club Names
struct ClubType {
    static let driver: Int16 = 0
    static let wood: Int16 = 1
    static let iron: Int16 = 2
    static let wedge: Int16 = 3
    static let putter: Int16 = 4

    static func name(for type: Int16) -> String {
        switch type {
        case driver: return "Driver"
        case wood: return "Wood"
        case iron: return "Iron"
        case wedge: return "Wedge"
        case putter: return "Putter"
        default: return "Unknown"
        }
    }
}

// MARK: - Club Names
struct ClubName {
    static let driver = "Driver"
    static let putter = "Putter"
    static let wedge = "Wedge"
    static let chip = "Chip"
    
    static let wedgeClubs = ["Pitching Wedge", "Gap Wedge", "Sand Wedge", "Lob Wedge"]
}

// MARK: - Chart Display Constants
struct ChartDisplay {
    struct Putting {
        static let xAxisRange: ClosedRange<Double> = -12...12
        static let yAxisRange: ClosedRange<Double> = -12...12
        static let xAxisMarks = [-12, 0, 12]
        static let yAxisMarks = [-12, -6, 0, 6, 12]
        static let unit = "in"
    }
    
    struct Chipping {
        static let xAxisRange: ClosedRange<Double> = -10...10
        static let yAxisRange: ClosedRange<Double> = -10...10
        static let xAxisMarks = [-10, 0, 10]
        static let yAxisMarks = [-10, -5, 0, 5, 10]
        static let unit = "ft"
    }
    
    struct FullShot {
        static let xAxisRange: ClosedRange<Double> = -75...75
        static let yAxisRange: ClosedRange<Double> = 0...400
        static let xAxisMarks = [-50, 0, 50]
        static let yAxisMarks = [0, 100, 200, 300, 400]
        static let unit = "yds"
    }
}

// MARK: - Field Categories
struct FieldCategory {
    static let course = "Course"
    static let shot = "Shot"
    static let mental = "Mental"
    static let custom = "Custom"
    
    static let allCategories = [course, shot, mental, custom]
}

// MARK: - Weather Options
struct WeatherOptions {
    static let clear = "Clear"
    static let cloudy = "Cloudy"
    static let rainy = "Rainy"
    static let windy = "Windy"
    
    static let allOptions = [clear, cloudy, rainy, windy]
}

// MARK: - Wind Direction Options
struct WindDirectionOptions {
    static let headwind = "Headwind"
    static let downwind = "Downwind"
    static let crosswindLeft = "Crosswind (L)"
    static let crosswindRight = "Crosswind (R)"
    
    static let allOptions = [headwind, downwind, crosswindLeft, crosswindRight]
}

// MARK: - Strike Options
struct StrikeOptions {
    static let fat = "Fat"
    static let center = "Center"
    static let thin = "Thin"
    
    static let allOptions = [fat, center, thin]
}

// MARK: - Face Location Options
struct FaceLocationOptions {
    static let heel = "Heel"
    static let center = "Center"
    static let toe = "Toe"
    
    static let allOptions = [heel, center, toe]
}

// MARK: - Shape Options
struct ShapeOptions {
    static let draw = "Draw"
    static let straight = "Straight"
    static let fade = "Fade"
    
    static let allOptions = [draw, straight, fade]
}

// MARK: - Lie Type Options
struct LieType {
    static let tee: Int16 = 0
    static let fairway: Int16 = 1
    static let rough: Int16 = 2
    static let sand: Int16 = 3
    static let penaltyArea: Int16 = 4
    static let green: Int16 = 5
    static let deepRough: Int16 = 6
    static let bare: Int16 = 7
}

struct LieTypeOptions {
    static let tee = "Tee"
    static let fairway = "Fairway"
    static let rough = "Rough"
    static let sand = "Sand"
    static let penaltyArea = "Penalty Area"
    static let green = "Green"
    static let deepRough = "Deep Rough"
    static let bare = "Bare"
    
    static let allOptions = [tee, fairway, rough, sand, deepRough, bare, penaltyArea, green]
    
    static func name(for type: Int16) -> String {
        switch type {
        case LieType.tee: return "Tee"
        case LieType.fairway: return "Fairway"
        case LieType.rough: return "Rough"
        case LieType.sand: return "Sand"
        case LieType.penaltyArea: return "Penalty Area"
        case LieType.green: return "Green"
        case LieType.deepRough: return "Deep Rough"
        case LieType.bare: return "Bare"
        default: return "Unknown"
        }
    }
}

// MARK: - Mental Game Options
struct ShotOutcome {
    static let mishit: Int16 = 0
}

// MARK: - Mental Game Options
struct MentalGameOptions {
    static let poor = "Poor"
    static let average = "Average"
    static let great = "Great"
    
    static let allOptions = [poor, average, great]
}

// MARK: - Elevation Options
struct ElevationOptions {
    static let uphill = "Uphill"
    static let flat = "Flat"
    static let downhill = "Downhill"
    
    static let allOptions = [uphill, flat, downhill]
}

// MARK: - Notification Names
struct NotificationNames {
    static let dataDeleted = Notification.Name("com.qg.data.deleted")
}
 
import SwiftUI

extension Color {
    static var chartColors: [Color] {
        return [
            .blue,
            .green,
            .red,
            .orange,
            .purple,
            .pink,
            .yellow,
            .cyan,
            .indigo,
            .mint
        ]
    }
}
