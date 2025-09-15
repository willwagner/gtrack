import Foundation
import CoreData

struct CodablePointRange: Codable, Hashable {
    let xMin: Double
    let yMin: Double
    let xMax: Double
    let yMax: Double
}

struct CodableRange: Codable, Hashable {
    let lowerBound: Double
    let upperBound: Double

    var toRange: ClosedRange<Double> {
        lowerBound...upperBound
    }

    init(from range: ClosedRange<Double>) {
        self.lowerBound = range.lowerBound
        self.upperBound = range.upperBound
    }
}


enum SeriesValue: Hashable, Codable {
    case strings(Set<String>)
    case ranges([CodableRange])
    case dateRanges([DateInterval])
    case pointRanges([CodablePointRange])
    
    enum CodingKeys: String, CodingKey {
        case type, strings, ranges, dateRanges, pointRanges
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .strings(let values):
            try container.encode("strings", forKey: .type)
            try container.encode(values, forKey: .strings)
        case .ranges(let values):
            try container.encode("ranges", forKey: .type)
            try container.encode(values, forKey: .ranges)
        case .dateRanges(let values):
            try container.encode("dateRanges", forKey: .type)
            try container.encode(values, forKey: .dateRanges)
        case .pointRanges(let values):
            try container.encode("pointRanges", forKey: .type)
            try container.encode(values, forKey: .pointRanges)
        }
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "strings":
            let values = try container.decode(Set<String>.self, forKey: .strings)
            self = .strings(values)
        case "ranges":
            let values = try container.decode([CodableRange].self, forKey: .ranges)
            self = .ranges(values)
        case "dateRanges":
            let values = try container.decode([DateInterval].self, forKey: .dateRanges)
            self = .dateRanges(values)
        case "pointRanges":
            let values = try container.decode([CodablePointRange].self, forKey: .pointRanges)
            self = .pointRanges(values)
        default:
            throw DecodingError.dataCorruptedError(forKey: .type, in: container, debugDescription: "Invalid SeriesValue type")
        }
    }
}

class ChartSeriesItem: Identifiable, ObservableObject, Hashable {
    let id = UUID()
    @Published var field: ChartField
    @Published var values: SeriesValue
    let chartType: ChartType

    init(field: ChartField, values: SeriesValue, chartType: ChartType = .fullShot) {
        self.field = field
        self.values = values
        self.chartType = chartType
    }

    var name: String {
        switch values {
        case .strings(let selectedStrings):
            guard !selectedStrings.isEmpty else { return "New Series" }
            return selectedStrings.joined(separator: ", ")
        case .ranges(let selectedRanges):
            guard !selectedRanges.isEmpty else { return "New Series" }
            return selectedRanges.map { codableRange in
                let range = codableRange.toRange
                if case .builtIn(let builtInField) = field, builtInField == .lateral {
                    let minDir = range.lowerBound >= 0 ? "Right" : "Left"
                    let maxDir = range.upperBound >= 0 ? "Right" : "Left"
                    let unit = field.unit(for: chartType)
                    return "\(String(format: "%.0f", abs(range.lowerBound))) \(unit) \(minDir) to \(String(format: "%.0f", abs(range.upperBound))) \(unit) \(maxDir)"
                } else if case .builtIn(let builtInField) = field, (builtInField == .distance || builtInField == .adjustedDistance) && chartType == .putting {
                    return "Between \(String(format: "%.0f", range.lowerBound)) to \(String(format: "%.0f", range.upperBound)) ft"
                } else {
                    let unit = field.unit(for: chartType)
                    return "\(String(format: "%.0f", range.lowerBound))-\(String(format: "%.0f", range.upperBound)) \(unit)"
                }
            }.joined(separator: ", ")
        case .dateRanges(let selectedRanges):
            guard !selectedRanges.isEmpty else { return "New Series" }
            let formatter = DateFormatter()
            formatter.dateStyle = .short
            return selectedRanges.map { range in
                "\(formatter.string(from: range.start))-\(formatter.string(from: range.end))"
            }.joined(separator: ", ")
        case .pointRanges(let selectedRanges):
            guard !selectedRanges.isEmpty else { return "New Series" }
            return selectedRanges.map { "(X: \($0.xMin)-\($0.xMax), Y: \($0.yMin)-\($0.yMax))" }.joined(separator: ", ")
        }
    }

    var description: String {
        if case .builtIn(let builtInField) = field, (builtInField == .distance || builtInField == .adjustedDistance) && chartType == .putting {
            // For putting distance, just show the range without field name
            return name
        } else {
            return "\(field.name): \(name)"
        }
    }

    func asChartBuilderItem() -> ChartBuilderItem {
        let filterValue: FilterValue
        switch self.values {
        case .strings(let set):
            filterValue = .string(set.first ?? "")
        case .ranges(let ranges):
            filterValue = .range(ranges.first?.lowerBound ?? 0, ranges.first?.upperBound ?? 100)
        case .dateRanges(let ranges):
            filterValue = .dateRange(ranges.first?.start ?? Date(), ranges.first?.end ?? Date())
        case .pointRanges(let ranges):
            filterValue = .pointRange(ranges.first ?? CodablePointRange(xMin: 0, yMin: 0, xMax: 0, yMax: 0))
        }
        return ChartBuilderItem(field: self.field, value: filterValue, chartType: self.chartType)
    }

    static func == (lhs: ChartSeriesItem, rhs: ChartSeriesItem) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
} 