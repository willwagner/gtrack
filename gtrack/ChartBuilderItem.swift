import Foundation
import Combine
import SwiftUI
import CoreData

enum FilterValue: Hashable, Codable {
    case string(String)
    case range(Double, Double)
    case dateRange(Date, Date)
    case pointRange(CodablePointRange)

    enum CodingKeys: String, CodingKey {
        case type, string, min, max, start, end, pointRange
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .string(let value):
            try container.encode("string", forKey: .type)
            try container.encode(value, forKey: .string)
        case .range(let min, let max):
            try container.encode("range", forKey: .type)
            try container.encode(min, forKey: .min)
            try container.encode(max, forKey: .max)
        case .dateRange(let start, let end):
            try container.encode("dateRange", forKey: .type)
            try container.encode(start, forKey: .start)
            try container.encode(end, forKey: .end)
        case .pointRange(let value):
            try container.encode("pointRange", forKey: .type)
            try container.encode(value, forKey: .pointRange)
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "string":
            let value = try container.decode(String.self, forKey: .string)
            self = .string(value)
        case "range":
            let min = try container.decode(Double.self, forKey: .min)
            let max = try container.decode(Double.self, forKey: .max)
            self = .range(min, max)
        case "dateRange":
            let start = try container.decode(Date.self, forKey: .start)
            let end = try container.decode(Date.self, forKey: .end)
            self = .dateRange(start, end)
        case "pointRange":
            let value = try container.decode(CodablePointRange.self, forKey: .pointRange)
            self = .pointRange(value)
        default:
            throw DecodingError.dataCorruptedError(forKey: .type, in: container, debugDescription: "Invalid FilterValue type")
        }
    }
}

class ChartBuilderItem: Identifiable, ObservableObject, Hashable {
    let id = UUID()
    @Published var field: ChartField
    @Published var value: FilterValue
    let chartType: ChartType

    init(field: ChartField, value: FilterValue, chartType: ChartType = .fullShot) {
        self.field = field
        self.value = value
        self.chartType = chartType
    }

    static func == (lhs: ChartBuilderItem, rhs: ChartBuilderItem) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    // MARK: - Methods for View Logic
    
    func isInputValid(value: FilterValue) -> Bool {
        switch field {
        case .builtIn(let builtInField):
            switch builtInField {
            case .club, .course, .roundType, .weather, .hole, .lieType, .commitmentLevel, .focusLevel, .planning, .shape, .windDirection, .faceLocation, .strike:
                if case .string(let stringValue) = value {
                    return !stringValue.isEmpty
                }
                return false
            case .lie:
                if case .pointRange(let range) = value {
                    return range.xMin != 0 || range.yMin != 0 || range.xMax != 0 || range.yMax != 0
                }
                return false
            default:
                return true
            }
        case .custom(let attr):
            // Check if the custom attribute is enabled for this chart type
            switch chartType {
            case .fullShot:
                // For full shot charts, check if enabled for Drive (0) or Approach (1)
                return attr.isEnabledForShotType(ShotType.fullShot) || attr.isEnabledForShotType(ShotType.approach)
            case .wedge:
                return attr.isEnabledForShotType(ShotType.wedge) // Wedge
            case .chipping:
                return attr.isEnabledForShotType(ShotType.chip) // Chip
            case .putting:
                return attr.isEnabledForShotType(ShotType.putt) // Putt
            }
        }
    }
    
    @ViewBuilder
    func valueView(for value: Binding<FilterValue>, clubs: FetchedResults<Club>, courses: FetchedResults<Course>) -> some View {
        let stringBinding = Binding<String>(
            get: {
                if case .string(let stringValue) = value.wrappedValue { return stringValue }
                return ""
            },
            set: { value.wrappedValue = .string($0) }
        )

        switch field {
        case .builtIn(let builtInField):
            builtInValueView(for: builtInField, value: value, stringBinding: stringBinding, clubs: clubs, courses: courses)
        case .custom(let attr):
            customValueView(for: attr, value: value, stringBinding: stringBinding)
        }
    }

    // MARK: - Private View Builders
    
    @ViewBuilder
    private func pickerView(title: String, selection: Binding<String>, choices: [String]) -> some View {
        Section("Which \(title)?") {
            Picker(title, selection: selection) {
                Text("None").tag("")
                ForEach(choices, id: \.self) { choice in
                    Text(choice).tag(choice)
                }
            }
            .pickerStyle(.menu)
        }
    }

    @ViewBuilder
    private func rangeView(title: String, value: Binding<FilterValue>, unit: String) -> some View {
        let minBinding = Binding<Double>(
            get: {
                if case .range(let min, _) = value.wrappedValue { return min }
                return 0
            },
            set: { newValue in
                if case .range(_, let max) = value.wrappedValue { value.wrappedValue = .range(newValue, max) }
            }
        )
        
        let maxBinding = Binding<Double>(
            get: {
                if case .range(_, let max) = value.wrappedValue { return max }
                return 100
            },
            set: { newValue in
                if case .range(let min, _) = value.wrappedValue { value.wrappedValue = .range(min, newValue) }
            }
        )

        Section("Which \(title)?") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Between").bold()
                    Spacer()
                    SelectAllDoubleTextField(value: minBinding)
                        .frame(width: 70)
                        .textFieldStyle(.roundedBorder)
                    Text(unit)
                }
                HStack {
                    Text("To").bold()
                    Spacer()
                    SelectAllDoubleTextField(value: maxBinding)
                        .frame(width: 70)
                        .textFieldStyle(.roundedBorder)
                    Text(unit)
                }
            }
            .font(.footnote)
        }
    }
    
    @ViewBuilder
    private func builtInValueView(for builtInField: BuiltInField, value: Binding<FilterValue>, stringBinding: Binding<String>, clubs: FetchedResults<Club>, courses: FetchedResults<Course>) -> some View {
        switch builtInField {
        case .club:
            Section("Which Club?") {
                Picker("Club", selection: stringBinding) {
                    Text("None").tag("")
                    if chartType == .putting {
                        ForEach(clubs.filter { $0.club_type == ClubType.putter }) { club in
                            Text(club.name ?? "Unknown").tag(club.name ?? "")
                        }
                    } else if chartType == .chipping {
                        // For chipping, show all clubs except Putter
                        ForEach(clubs.filter { $0.name != "Putter" }) { club in
                            Text(club.name ?? "Unknown").tag(club.name ?? "")
                        }
                    } else {
                        ForEach(clubs.filter { $0.name != "Putter" }) { club in
                            Text(club.name ?? "Unknown").tag(club.name ?? "")
                        }
                    }
                }
                .pickerStyle(.menu)
            }
        case .course:
            Section("Which Course?") {
                Picker("Course", selection: stringBinding) {
                    Text("None").tag("")
                    ForEach(courses) { course in
                        Text(course.name ?? "Unknown").tag(course.name ?? "")
                    }
                }
                .pickerStyle(.menu)
            }
        case .lie:
            let unit = field.unit(for: chartType)
            PointRangeView(value: value, unit: unit, title: field.name, xLabel: "Side", yLabel: "Slope", xDirections: ["Left", "Right"], yDirections: ["Uphill", "Downhill"])
        case .roundType:
            if chartType == .putting {
                pickerView(title: "Round Type", selection: stringBinding, choices: ["Putting Green"])
            } else if chartType == .chipping {
                pickerView(title: "Round Type", selection: stringBinding, choices: ["Casual", "Range Session", "Chipping Session", "Tournament"])
            } else if chartType == .wedge {
                pickerView(title: "Round Type", selection: stringBinding, choices: ["Casual", "Range Session", "Wedge Session", "Tournament"])
            } else {
                pickerView(title: "Round Type", selection: stringBinding, choices: ["Casual", "Range Session", "Tournament"])
            }
        case .weather:
            pickerView(title: "Weather", selection: stringBinding, choices: ["Clear", "Cloudy", "Rainy", "Windy"])
        case .windDirection:
            pickerView(title: "Wind Direction", selection: stringBinding, choices: ["Head Wind", "Tail Wind", "Left", "Right"])
        case .strike:
            pickerView(title: "Strike", selection: stringBinding, choices: ["Fat", "Center","Thin"])
        case .faceLocation:
            pickerView(title: "Face Location", selection: stringBinding, choices: ["Heel", "Center","Toe"])
        case .shape:
            pickerView(title: "Shape", selection: stringBinding, choices: ["Draw", "Straight","Fade"])

        case .hole:
            pickerView(title: "Hole", selection: stringBinding, choices: (1...18).map { String($0) })
        case .lieType:
            pickerView(title: "Lie Type", selection: stringBinding, choices: ["Tee", "Fairway", "Rough", "Sand", "Penalty Area", "Green"])
        case .commitmentLevel, .focusLevel, .planning:
            pickerView(title: builtInField.rawValue, selection: stringBinding, choices: ["Poor", "Average", "Great"])
        case .puttBreak, .puttSlope:
            let unit = field.unit(for: chartType)
            rangeView(title: builtInField.rawValue, value: value, unit: unit)
        case .chipDistanceToGreen, .chipDistanceGreenToHole:
            let unit = field.unit(for: chartType)
            rangeView(title: builtInField.rawValue, value: value, unit: unit)
        case .elevation:
            pickerView(title: "Elevation", selection: stringBinding, choices: ["Uphill", "Flat", "Downhill"])
        case .distance, .adjustedDistance:
            if chartType == .putting {
                feetInchesRangeView(title: builtInField.rawValue, value: value)
            } else if chartType == .chipping {
                let unit = field.unit(for: chartType)
                rangeView(title: builtInField.rawValue, value: value, unit: unit)
            } else {
                let unit = field.unit(for: chartType)
                rangeView(title: builtInField.rawValue, value: value, unit: unit)
            }
        case .windSpeed, .temperature, .lateral:
            let unit = field.unit(for: chartType)
            rangeView(title: builtInField.rawValue, value: value, unit: unit)
        case .date:
            Section("Which Date Range?") {
                DatePicker("Start", selection: Binding(
                    get: {
                        if case .dateRange(let start, _) = value.wrappedValue { return start }
                        return Date()
                    },
                    set: { newStart in
                        if case .dateRange(_, let end) = value.wrappedValue {
                            value.wrappedValue = .dateRange(newStart, end)
                        } else {
                            value.wrappedValue = .dateRange(newStart, Date())
                        }
                    }
                ), displayedComponents: .date)
                DatePicker("End", selection: Binding(
                    get: {
                        if case .dateRange(_, let end) = value.wrappedValue { return end }
                        return Date()
                    },
                    set: { newEnd in
                        if case .dateRange(let start, _) = value.wrappedValue {
                            value.wrappedValue = .dateRange(start, newEnd)
                        } else {
                            value.wrappedValue = .dateRange(Date(), newEnd)
                        }
                    }
                ), displayedComponents: .date)
            }
        }
    }
    
    @ViewBuilder
    private func feetInchesRangeView(title: String, value: Binding<FilterValue>) -> some View {
        let minBinding = Binding<Double>(
            get: {
                if case .range(let min, _) = value.wrappedValue { return min }
                return 0
            },
            set: { newValue in
                if case .range(_, let max) = value.wrappedValue { value.wrappedValue = .range(newValue, max) }
            }
        )
        
        let maxBinding = Binding<Double>(
            get: {
                if case .range(_, let max) = value.wrappedValue { return max }
                return 100
            },
            set: { newValue in
                if case .range(let min, _) = value.wrappedValue { value.wrappedValue = .range(min, newValue) }
            }
        )

        Section("Which \(title)?") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Between").bold()
                    Spacer()
                    SelectAllDoubleTextField(value: minBinding)
                        .frame(width: 70)
                        .textFieldStyle(.roundedBorder)
                    Text("ft")
                }
                HStack {
                    Text("To").bold()
                    Spacer()
                    SelectAllDoubleTextField(value: maxBinding)
                        .frame(width: 70)
                        .textFieldStyle(.roundedBorder)
                    Text("ft")
                }
            }
            .font(.footnote)
        }
    }
    
    @ViewBuilder
    private func customValueView(for attr: CustomAttribute, value: Binding<FilterValue>, stringBinding: Binding<String>) -> some View {
        if attr.type == 0 { // Number
            rangeView(title: attr.name ?? "", value: value, unit: attr.units ?? "")
        } else { // Picker
            let options = (attr.options?.allObjects as? [AttributeOption])?
                .sorted { $0.order < $1.order }
                .compactMap { $0.name } ?? []
            pickerView(title: attr.name ?? "", selection: stringBinding, choices: options)
        }
    }
}

enum FilterValueType {
    case string
    case range
    case dateRange
    case pointRange
}

struct PointRangeView: View {
    @Binding var value: FilterValue
    let unit: String
    let title: String
    let xLabel: String
    let yLabel: String
    let xDirections: [String]
    let yDirections: [String]

    @State private var xVal1: Double = 0
    @State private var xDir1: String = ""
    @State private var xVal2: Double = 0
    @State private var xDir2: String = ""
    
    @State private var yVal1: Double = 0
    @State private var yDir1: String = ""
    @State private var yVal2: Double = 0
    @State private var yDir2: String = ""

    var body: some View {
        Section("Which \(title)?") {
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow {
                    Text(xLabel).bold()
                    TextField("", value: $xVal1, formatter: NumberFormatter()).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                    Text(unit)
                    Picker("", selection: $xDir1) { ForEach(xDirections, id: \.self) { Text($0) } }.pickerStyle(.menu)
                }
                GridRow {
                    Text("To").bold()
                    TextField("", value: $xVal2, formatter: NumberFormatter()).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                    Text(unit)
                    Picker("", selection: $xDir2) { ForEach(xDirections, id: \.self) { Text($0) } }.pickerStyle(.menu)
                }
                GridRow {
                    Text(yLabel).bold()
                    TextField("", value: $yVal1, formatter: NumberFormatter()).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                    Text(unit)
                    Picker("", selection: $yDir1) { ForEach(yDirections, id: \.self) { Text($0) } }.pickerStyle(.menu)
                }
                GridRow {
                    Text("To").bold()
                    TextField("", value: $yVal2, formatter: NumberFormatter()).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                    Text(unit)
                    Picker("", selection: $yDir2) { ForEach(yDirections, id: \.self) { Text($0) } }.pickerStyle(.menu)
                }
            }
            .font(.footnote)
            .onAppear(perform: setup)
            .onChange(of: xVal1) { updateBinding() }
            .onChange(of: xDir1) { updateBinding() }
            .onChange(of: xVal2) { updateBinding() }
            .onChange(of: xDir2) { updateBinding() }
            .onChange(of: yVal1) { updateBinding() }
            .onChange(of: yDir1) { updateBinding() }
            .onChange(of: yVal2) { updateBinding() }
            .onChange(of: yDir2) { updateBinding() }
        }
    }

    private func setup() {
        xDir1 = xDirections.first ?? ""
        xDir2 = xDirections.last ?? ""
        yDir1 = yDirections.first ?? ""
        yDir2 = yDirections.last ?? ""

        if case .pointRange(let range) = value {
            let xMin = range.xMin, yMin = range.yMin, xMax = range.xMax, yMax = range.yMax
            xVal1 = abs(xMin)
            xDir1 = xMin >= 0 ? xDirections[1] : xDirections[0]
            xVal2 = abs(xMax)
            xDir2 = xMax >= 0 ? xDirections[1] : xDirections[0]
            
            yVal1 = abs(yMin)
            yDir1 = yMin >= 0 ? yDirections[1] : yDirections[0]
            yVal2 = abs(yMax)
            yDir2 = yMax >= 0 ? yDirections[1] : yDirections[0]
        }
    }
    
    private func updateBinding() {
        let xBound1 = xDir1 == xDirections[0] ? -abs(xVal1) : abs(xVal1)
        let xBound2 = xDir2 == xDirections[0] ? -abs(xVal2) : abs(xVal2)
        
        let yBound1 = yDir1 == yDirections[0] ? -abs(yVal1) : abs(yVal1)
        let yBound2 = yDir2 == yDirections[0] ? -abs(yVal2) : abs(yVal2)

        value = .pointRange(CodablePointRange(xMin: min(xBound1, xBound2), yMin: min(yBound1, yBound2), xMax: max(xBound1, xBound2), yMax: max(yBound1, yBound2)))
    }
}

struct LateralOffsetRangeView: View {
    @Binding var value: FilterValue
    let unit: String
    let title: String

    @State private var val1: Double = 0
    @State private var dir1: String = "Left"
    @State private var val2: Double = 0
    @State private var dir2: String = "Right"
    let directions = ["Left", "Right"]

    var body: some View {
        Section("Which \(title)?") {
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow {
                    Text("Between").bold()
                    TextField("", value: $val1, formatter: NumberFormatter())
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                    Text(unit)
                    Picker("", selection: $dir1) {
                        ForEach(directions, id: \.self) { Text($0) }
                    }
                    .pickerStyle(.menu)
                }
                GridRow {
                    Text("To").bold()
                    TextField("", value: $val2, formatter: NumberFormatter())
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                    Text(unit)
                    Picker("", selection: $dir2) {
                        ForEach(directions, id: \.self) { Text($0) }
                    }
                    .pickerStyle(.menu)
                }
            }
            .font(.footnote)
            .onAppear(perform: setup)
            .onChange(of: val1) { updateBinding() }
            .onChange(of: dir1) { updateBinding() }
            .onChange(of: val2) { updateBinding() }
            .onChange(of: dir2) { updateBinding() }
        }
    }

    private func setup() {
        if case .range(let min, let max) = value {
            val1 = abs(min)
            dir1 = min > 0 ? "Right" : "Left"

            val2 = abs(max)
            dir2 = max < 0 ? "Left" : "Right"
        }
    }

    private func updateBinding() {
        let bound1 = dir1 == "Left" ? -abs(val1) : abs(val1)
        let bound2 = dir2 == "Left" ? -abs(val2) : abs(val2)
        value = .range(min(bound1, bound2), max(bound1, bound2))
    }
} 
