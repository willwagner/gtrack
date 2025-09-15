import Foundation
import CoreData

// Represents the app's built-in fields.
enum BuiltInField: String, CaseIterable, Identifiable {
    case club = "Club"
    case course = "Course"
    case date = "Date"
    case roundType = "Round Type"
    case weather = "Weather"
    case windSpeed = "Wind Speed"
    case temperature = "Temperature"
    case hole = "Hole"
    case lieType = "Lie Type"
    case lie = "Lie"
    case distance = "Distance"
    case adjustedDistance = "Adjusted Distance"
    case commitmentLevel = "Commitment Level"
    case focusLevel = "Focus Level"
    case planning = "Planning"
    case elevation = "Elevation"
    case windDirection = "Wind Direction"
    case faceLocation = "Face Location"
    case strike = "Strike"
    case shape = "Shape"
    case lateral = "Lateral"
    case puttBreak = "Break"
    case puttSlope = "Slope"
    case chipDistanceToGreen = "Distance to Green"
    case chipDistanceGreenToHole = "Distance Green to Hole"
    
    var id: String { self.rawValue }

    var category: String {
        switch self {
        case .course, .date, .roundType, .temperature, .hole: return "Course"
        case .club, .windSpeed, .windDirection, .lie, .lieType, .elevation, .puttBreak, .puttSlope, .distance, .adjustedDistance, .lateral, .shape, .faceLocation, .strike, .chipDistanceToGreen, .chipDistanceGreenToHole: return "Shot"
        case .commitmentLevel, .focusLevel, .planning: return "Mental"
        default: return "Other"
        }
    }
}

// A unified wrapper that can represent either a built-in field or a user-created custom attribute.
enum ChartField: Hashable, Identifiable {
    case builtIn(BuiltInField)
    case custom(CustomAttribute)

    var id: String {
        switch self {
        case .builtIn(let field): return field.id
        case .custom(let attr): return attr.id!.uuidString
        }
    }

    var name: String {
        switch self {
        case .builtIn(let field): return field.rawValue
        case .custom(let attr): return attr.name ?? "Unnamed"
        }
    }
    
    func unit(for chartType: ChartType = .fullShot) -> String {
        switch self {
        case .builtIn(let field):
            switch field {
            case .distance, .adjustedDistance:
                if chartType == .putting || chartType == .chipping {
                    return "ft"
                } else {
                    return "yds"
                }
            case .lateral, .lie: return "yds"
            case .puttBreak, .puttSlope: return "%"
            case .chipDistanceToGreen, .chipDistanceGreenToHole: return "ft"
            case .windSpeed: return "mph"
            case .temperature: return "°F"
            default: return ""
            }
        case .custom(let attr):
            return attr.units ?? ""
        }
    }
    
    var category: String {
        switch self {
        case .builtIn(let field):
            return field.category
        case .custom:
            return "Custom"
        }
    }

    var valueType: FilterValueType {
        switch self {
        case .builtIn(let field):
            switch field {
            case .date: return .dateRange
            case .windSpeed, .temperature, .distance, .adjustedDistance, .lateral, .puttBreak, .puttSlope, .chipDistanceToGreen, .chipDistanceGreenToHole: return .range
            case .lie: return .pointRange
            default: return .string
            }
        case .custom(let attr):
            return attr.type == CustomAttributeType.number ? .range : .string // 0 for Number (Range), 1 for Picker (String)
        }
    }
} 
 