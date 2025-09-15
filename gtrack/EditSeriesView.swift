import SwiftUI
import CoreData

struct EditSeriesView: View {
    @StateObject private var tempItem: ChartSeriesItem
    let chartType: ChartType
    var onSave: (ChartSeriesItem) -> Void
    @Environment(\.dismiss) var dismiss

    @State private var showAddRangeSheet = false
    @State private var newRangeMin: Double = 0
    @State private var newRangeMax: Double = 100
    
    @State private var showAddLateralOffsetRangeSheet = false
    @State private var newLateralOffsetVal1: Double = 0
    @State private var newLateralOffsetDir1: String = "Left"
    @State private var newLateralOffsetVal2: Double = 0
    @State private var newLateralOffsetDir2: String = "Right"
    let sideDirections = ["Left", "Right"]

    @State private var showAddDateRangeSheet = false
    @State private var newDateRangeStart = Date()
    @State private var newDateRangeEnd = Date()

    @State private var showAddLieRangeSheet = false
    @State private var newLieXVal1: Double = 0
    @State private var newLieXDir1: String = "Left"
    @State private var newLieXVal2: Double = 0
    @State private var newLieXDir2: String = "Right"
    @State private var newLieYVal1: Double = 0
    @State private var newLieYDir1: String = "Downhill"
    @State private var newLieYVal2: Double = 0
    @State private var newLieYDir2: String = "Uphill"
    let slopeDirections = ["Uphill", "Downhill"]

    private let columns: [GridItem] = Array(repeating: .init(.flexible()), count: 3)
    private let categories = ["Course", "Shot", "Mental", "Custom"]
    @State private var showingPutterSelection = false

    // Fetch requests for all possible option values
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Club.order, ascending: true)], predicate: NSPredicate(format: "is_owned == true"))
    private var clubs: FetchedResults<Club>
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Course.name, ascending: true)])
    private var courses: FetchedResults<Course>
    // Fetch request for custom attributes
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \CustomAttribute.name, ascending: true)])
    private var customAttributes: FetchedResults<CustomAttribute>
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Club.order, ascending: true)],
        predicate: NSPredicate(format: "is_owned == true AND club_type == %d", ClubType.putter)
    )
    private var ownedPutters: FetchedResults<Club>
    
    // Computed property to filter custom attributes based on chart type
    private var filteredCustomAttributes: [CustomAttribute] {
        return customAttributes.filter { attribute in
            // For chart building, we need to check if the attribute is enabled for the shot types
            // that this chart type includes
            switch chartType {
            case .fullShot:
                return attribute.isEnabledForShotType(ShotType.fullShot) || attribute.isEnabledForShotType(ShotType.approach) // Drive or Approach
            case .wedge:
                return attribute.isEnabledForShotType(ShotType.wedge) // Wedge
            case .chipping:
                return attribute.isEnabledForShotType(ShotType.chip) // Chip
            case .putting:
                return attribute.isEnabledForShotType(ShotType.putt) // Putt
            }
        }
    }

    init(item: ChartSeriesItem, chartType: ChartType, onSave: @escaping (ChartSeriesItem) -> Void) {
        _tempItem = StateObject(wrappedValue: ChartSeriesItem(
            field: item.field,
            values: item.values,
            chartType: chartType
        ))
        self.chartType = chartType
        self.onSave = onSave
    }

    var body: some View {
        NavigationView {
            Form {
                fieldSelectionView
                
                valuesView
            }
            .navigationTitle("Edit Series")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onSave(tempItem)
                        dismiss()
                    }
                    .disabled(isDoneDisabled)
                }
            }
            .sheet(isPresented: $showAddRangeSheet) {
                addRangeSheet
            }
            .sheet(isPresented: $showAddDateRangeSheet) {
                addDateRangeSheet
            }
            .sheet(isPresented: $showAddLateralOffsetRangeSheet) {
                addLateralOffsetRangeSheet
            }
            .sheet(isPresented: $showAddLieRangeSheet) {
                addLieRangeSheet
            }
        }
    }

    @ViewBuilder
    private var fieldSelectionView: some View {
        ForEach(categories, id: \.self) { category in
            if category == "Custom" {
                if !filteredCustomAttributes.isEmpty {
                    Section(category) {
                        LazyVGrid(columns: columns) {
                            customAttributeCells
                        }
                    }
                    .padding(.vertical, -5)
                }
            } else {
                Section(category) {
                    LazyVGrid(columns: columns) {
                        builtInFieldCells(for: category)
                    }
                }
                .padding(.vertical, -5)
            }
        }
    }

    @ViewBuilder
    private var customAttributeCells: some View {
        ForEach(filteredCustomAttributes) { attr in
            fieldCell(for: .custom(attr))
        }
    }
    
    private var fields: [BuiltInField] {
        let allFields = BuiltInField.allCases
        if chartType == .putting {
            // Filter for putting-specific fields
            var puttingFields: [BuiltInField] = [.course, .date, .roundType, .weather, .hole, .distance, .commitmentLevel, .focusLevel, .planning, .puttBreak, .puttSlope]
            if ownedPutters.count > 1 {
                puttingFields.append(.club)
            }
            return allFields.filter { puttingFields.contains($0) }
        } else if chartType == .chipping {
            // Filter for chipping-specific fields
            return allFields.filter {
                switch $0 {
                case .course, .date, .roundType, .weather, .hole, .distance, .chipDistanceToGreen, .chipDistanceGreenToHole, .club, .lieType, .lie, .commitmentLevel, .focusLevel, .planning, .puttBreak, .puttSlope:
                    return true
                default:
                    return false
                }
            }
        } else if chartType == .wedge {
            // Filter for wedge-specific fields
            return allFields.filter {
                switch $0 {
                case .course, .date, .roundType, .weather, .hole, .distance, .club, .lieType, .lie, .commitmentLevel, .focusLevel, .planning:
                    return true
                default:
                    return false
                }
            }
        } else {
            // Filter for full-shot-specific fields
            return allFields.filter {
                switch $0 {
                case .puttBreak, .puttSlope, .chipDistanceToGreen, .chipDistanceGreenToHole:
                    return false // Exclude putting-specific and chipping-specific fields
                default:
                    return true
                }
            }
        }
    }
    
    @ViewBuilder
    private func builtInFieldCells(for category: String) -> some View {
        ForEach(fields.filter { $0.category == category }) { builtInField in
            fieldCell(for: .builtIn(builtInField))
        }
    }
    
    @ViewBuilder
    private func fieldCell(for field: ChartField) -> some View {
        Text(field.name)
            .font(.caption)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(tempItem.field == field ? Color.accentColor : Color.gray.opacity(0.2))
            .foregroundColor(tempItem.field == field ? .white : .primary)
            .cornerRadius(8)
            .onTapGesture {
                tempItem.field = field
                if field.valueType == .string {
                    tempItem.values = .strings([])
                } else if field.valueType == .dateRange {
                    tempItem.values = .dateRanges([])
                } else if field.valueType == .pointRange {
                    tempItem.values = .pointRanges([])
                } else {
                    tempItem.values = .ranges([])
                }
            }
    }

    private var isDoneDisabled: Bool {
        switch tempItem.values {
        case .strings(let selectedValues):
            return selectedValues.isEmpty
        case .ranges(let selectedRanges):
            return selectedRanges.isEmpty
        case .dateRanges(let selectedRanges):
            return selectedRanges.isEmpty
        case .pointRanges(let selectedRanges):
            return selectedRanges.isEmpty
        }
    }

    @ViewBuilder
    private var valuesView: some View {
        switch tempItem.field.valueType {
        case .string:
            optionsListView
        case .range:
            rangeListView
        case .pointRange:
            lieRangeListView
        case .dateRange:
            dateRangeListView
        }
    }
    
    @ViewBuilder
    private var lieRangeListView: some View {
        Section("Lie Ranges") {
            if case .pointRanges(let ranges) = tempItem.values {
                ForEach(ranges.indices, id: \.self) { i in
                    let range = ranges[i]
                    Text("X: \(range.xMin)-\(range.xMax), Y: \(range.yMin)-\(range.yMax)")
                }
                .onDelete { indexSet in
                    if case .pointRanges(var currentRanges) = tempItem.values {
                        currentRanges.remove(atOffsets: indexSet)
                        tempItem.values = .pointRanges(currentRanges)
                    }
                }
            }
            Button("Add Lie Range") {
                newLieXVal1 = 0; newLieXDir1 = "Left"
                newLieXVal2 = 0; newLieXDir2 = "Right"
                newLieYVal1 = 0; newLieYDir1 = "Downhill"
                newLieYVal2 = 0; newLieYDir2 = "Uphill"
                showAddLieRangeSheet = true
            }
        }
    }
    
    @ViewBuilder
    private var dateRangeListView: some View {
        Section("Date Ranges") {
            if case .dateRanges(let ranges) = tempItem.values {
                ForEach(ranges, id: \.self) { range in
                    Text("\(range.start.formatted(date: .abbreviated, time: .omitted)) - \(range.end.formatted(date: .abbreviated, time: .omitted))")
                }
                .onDelete { indexSet in
                    if case .dateRanges(var currentRanges) = tempItem.values {
                        currentRanges.remove(atOffsets: indexSet)
                        tempItem.values = .dateRanges(currentRanges)
                    }
                }
            }
            Button("Add Date Range") {
                newDateRangeStart = Date()
                newDateRangeEnd = Date()
                showAddDateRangeSheet = true
            }
        }
    }
    
    @ViewBuilder
    private var rangeListView: some View {
        Section("Ranges") {
            if case .ranges(let ranges) = tempItem.values {
                ForEach(ranges, id: \.self) { range in
                    if case .builtIn(let builtInField) = tempItem.field {
                        switch builtInField {
                        case .lateral:
                            Text(formatLateralOffset(range: range.toRange))
                        case .puttBreak:
                             Text(formatPuttBreak(range: range.toRange))
                        case .puttSlope:
                             Text(formatPuttSlope(range: range.toRange))
                        default:
                            let unit = tempItem.field.unit(for: chartType)
                            Text("\(String(format: "%.0f", range.lowerBound)) \(unit) to \(String(format: "%.0f", range.upperBound)) \(unit)")
                        }
                    }
                }
                .onDelete { indexSet in
                    if case .ranges(var currentRanges) = tempItem.values {
                        currentRanges.remove(atOffsets: indexSet)
                        tempItem.values = .ranges(currentRanges)
                    }
                }
            }
            Button("Add Range") {
                if case .builtIn(let builtInField) = tempItem.field, builtInField == .lateral || builtInField == .puttBreak || builtInField == .puttSlope {
                    newLateralOffsetVal1 = 0
                    newLateralOffsetDir1 = "Left"
                    newLateralOffsetVal2 = 0
                    newLateralOffsetDir2 = "Right"
                    showAddLateralOffsetRangeSheet = true
                } else {
                    newRangeMin = 0
                    newRangeMax = 100
                    showAddRangeSheet = true
                }
            }
        }
    }

    @ViewBuilder
    private var optionsListView: some View {
        let options = getOptions(for: tempItem.field)
        let header = optionsSectionHeader
        if !options.isEmpty && !header.isEmpty {
            Section(header) {
                List {
                    ForEach(options, id: \.self) { option in
                        Button(action: {
                            if case .strings(var selectedValues) = tempItem.values {
                                if selectedValues.contains(option) {
                                    selectedValues.remove(option)
                                } else {
                                    selectedValues.insert(option)
                                }
                                tempItem.values = .strings(selectedValues)
                            }
                        }) {
                            HStack {
                                Text(option)
                                Spacer()
                                if case .strings(let selectedValues) = tempItem.values, selectedValues.contains(option) {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                        .foregroundColor(.primary)
                    }
                }
            }
        }
    }
    
    private var addLieRangeSheet: some View {
        NavigationView {
            Form {
                Section("New Lie Range") {
                    let unit = tempItem.field.unit(for: chartType)
                    LieRangeView(
                        xVal1: $newLieXVal1, xDir1: $newLieXDir1,
                        xVal2: $newLieXVal2, xDir2: $newLieXDir2,
                        yVal1: $newLieYVal1, yDir1: $newLieYDir1,
                        yVal2: $newLieYVal2, yDir2: $newLieYDir2,
                        unit: unit,
                        sideDirections: sideDirections,
                        slopeDirections: slopeDirections
                    )
                }
            }
            .navigationTitle("Add Lie Range")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddLieRangeSheet = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        if case .pointRanges(var ranges) = tempItem.values {
                            let xBound1 = newLieXDir1 == "Left" ? -abs(newLieXVal1) : abs(newLieXVal1)
                            let xBound2 = newLieXDir2 == "Left" ? -abs(newLieXVal2) : abs(newLieXVal2)
                            let yBound1 = newLieYDir1 == "Downhill" ? -abs(newLieYVal1) : abs(newLieYVal1)
                            let yBound2 = newLieYDir2 == "Downhill" ? -abs(newLieYVal2) : abs(newLieYVal2)

                            let newRange = CodablePointRange(
                                xMin: min(xBound1, xBound2), yMin: min(yBound1, yBound2),
                                xMax: max(xBound1, xBound2), yMax: max(yBound1, yBound2)
                            )
                            ranges.append(newRange)
                            tempItem.values = .pointRanges(ranges)
                        }
                        showAddLieRangeSheet = false
                    }
                }
            }
        }
    }
    
    private var addLateralOffsetRangeSheet: some View {
        NavigationView {
            Form {
                Section("New Lateral Offset Range") {
                    Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 8) {
                        GridRow {
                            Text("Between").bold()
                            TextField("", value: $newLateralOffsetVal1, formatter: NumberFormatter())
                                .keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                            let unit = tempItem.field.unit(for: chartType)
                            Text(unit)
                            Picker("", selection: $newLateralOffsetDir1) {
                                ForEach(sideDirections, id: \.self) { Text($0) }
                            }.pickerStyle(.menu)
                        }
                        GridRow {
                            Text("To").bold()
                            TextField("", value: $newLateralOffsetVal2, formatter: NumberFormatter())
                                .keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                            let unit = tempItem.field.unit(for: chartType)
                            Text(unit)
                            Picker("", selection: $newLateralOffsetDir2) {
                                ForEach(sideDirections, id: \.self) { Text($0) }
                            }.pickerStyle(.menu)
                        }
                    }
                    .font(.footnote)
                }
            }
            .navigationTitle("Add Range")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddLateralOffsetRangeSheet = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        if case .ranges(var ranges) = tempItem.values {
                            let bound1 = newLateralOffsetDir1 == "Left" ? -abs(newLateralOffsetVal1) : abs(newLateralOffsetVal1)
                            let bound2 = newLateralOffsetDir2 == "Left" ? -abs(newLateralOffsetVal2) : abs(newLateralOffsetVal2)
                            let newRange = CodableRange(from: min(bound1, bound2)...max(bound1, bound2))
                            ranges.append(newRange)
                            tempItem.values = .ranges(ranges.sorted(by: { $0.lowerBound < $1.lowerBound }))
                        }
                        showAddLateralOffsetRangeSheet = false
                    }
                }
            }
        }
    }

    private var addDateRangeSheet: some View {
        NavigationView {
            Form {
                Section("New Date Range") {
                    DatePicker("Start", selection: $newDateRangeStart, displayedComponents: .date)
                    DatePicker("End", selection: $newDateRangeEnd, displayedComponents: .date)
                }
            }
            .navigationTitle("Add Date Range")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddDateRangeSheet = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        if case .dateRanges(var ranges) = tempItem.values {
                            let newRange = DateInterval(start: min(newDateRangeStart, newDateRangeEnd), end: max(newDateRangeStart, newDateRangeEnd))
                            ranges.append(newRange)
                            tempItem.values = .dateRanges(ranges.sorted(by: { $0.start < $1.start }))
                        }
                        showAddDateRangeSheet = false
                    }
                }
            }
        }
    }

    private var optionsSectionHeader: String {
        "Select Values"
    }

    private func getOptions(for field: ChartField) -> [String] {
        switch field {
        case .builtIn(let builtInField):
            switch builtInField {
            case .club:
                if chartType == .putting {
                    return ownedPutters.compactMap { $0.name }
                } else if chartType == .chipping {
                    return clubs.filter { $0.name != "Putter" }.compactMap { $0.name }
                } else {
                    return clubs.filter { $0.name != "Putter" }.compactMap { $0.name }
                }
            case .course: return courses.compactMap { $0.name }
            case .roundType:
                if chartType == .putting {
                    return ["Putting Green"]
                } else if chartType == .chipping {
                    return ["Casual", "Range Session", "Chipping Session", "Tournament"]
                } else if chartType == .wedge {
                    return ["Casual", "Range Session", "Wedge Session", "Tournament"]
                } else {
                    return ["Casual", "Range Session", "Tournament"]
                }
            case .weather: return ["Clear", "Cloudy", "Rainy", "Windy"]
            case .hole: return (1...18).map { String($0) }
            case .lieType: 
                if chartType == .chipping {
                    return ["Tee", "Fairway", "Rough", "Sand", "Penalty Area", "Green"]
                } else {
                    return ["Tee", "Fairway", "Rough", "Sand", "Penalty Area", "Green"]
                }
            case .commitmentLevel, .focusLevel, .planning: return ["Poor", "Average", "Great"]
            case .shape: return ["Draw", "Straight", "Fade"]
            case .windDirection: return ["Headwind", "Downwind", "Crosswind (L)", "Crosswind (R)"]
            case .elevation: return ["Uphill", "Flat", "Downhill"]
            case .faceLocation: return ["Left", "Center", "Right"]
            case .strike: return ["Fat", "Center", "Thin"]
            default: return []
            }
        case .custom(let attr):
            return (attr.options?.allObjects as? [AttributeOption])?
                .sorted { $0.order < $1.order }
                .compactMap { $0.name } ?? []
        }
    }

    private func formatLateralOffset(range: ClosedRange<Double>) -> String {
        let min = range.lowerBound
        let max = range.upperBound
        let minDir = min >= 0 ? "Right" : "Left"
        let maxDir = max >= 0 ? "Right" : "Left"
        let unit = tempItem.field.unit(for: chartType)
        return "\(String(format: "%.0f", abs(min))) \(unit) \(minDir) to \(String(format: "%.0f", abs(max))) \(unit) \(maxDir)"
    }

    private func formatPuttBreak(range: ClosedRange<Double>) -> String {
        let min = range.lowerBound
        let max = range.upperBound
        let minDir = min >= 0 ? "Right" : "Left"
        let maxDir = max >= 0 ? "Right" : "Left"
        let unit = tempItem.field.unit(for: chartType)
        return "\(String(format: "%.0f", abs(min))) \(unit) \(minDir) to \(String(format: "%.0f", abs(max))) \(unit) \(maxDir)"
    }

    private func formatPuttSlope(range: ClosedRange<Double>) -> String {
        let min = range.lowerBound
        let max = range.upperBound
        let minDir = min >= 0 ? "Uphill" : "Downhill"
        let maxDir = max >= 0 ? "Uphill" : "Downhill"
        let unit = tempItem.field.unit(for: chartType)
        return "\(String(format: "%.0f", abs(min))) \(unit) \(minDir) to \(String(format: "%.0f", abs(max))) \(unit) \(maxDir)"
    }


    private var addRangeSheet: some View {
        NavigationView {
            Form {
                Section("New Range") {
                    let unit = tempItem.field.unit(for: chartType)
                    HStack {
                        Text("Min:")
                        TextField("Min", value: $newRangeMin, formatter: NumberFormatter())
                            .keyboardType(.numberPad)
                        Text(unit)
                    }
                    HStack {
                        Text("Max:")
                        TextField("Max", value: $newRangeMax, formatter: NumberFormatter())
                            .keyboardType(.numberPad)
                        Text(unit)
                    }
                }
            }
            .navigationTitle("Add Range")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddRangeSheet = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        if case .ranges(var ranges) = tempItem.values {
                            let newRange = CodableRange(from: min(newRangeMin, newRangeMax)...max(newRangeMin, newRangeMax))
                            ranges.append(newRange)
                            tempItem.values = .ranges(ranges.sorted(by: { $0.lowerBound < $1.lowerBound }))
                        }
                        showAddRangeSheet = false
                    }
                }
            }
        }
    }
}

struct LieRangeView: View {
    @Binding var xVal1: Double
    @Binding var xDir1: String
    @Binding var xVal2: Double
    @Binding var xDir2: String
    @Binding var yVal1: Double
    @Binding var yDir1: String
    @Binding var yVal2: Double
    @Binding var yDir2: String
    let unit: String
    let sideDirections: [String]
    let slopeDirections: [String]

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 8) {
            GridRow {
                Text("Side").bold()
                TextField("", value: $xVal1, formatter: NumberFormatter())
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                Text(unit)
                Picker("", selection: $xDir1) {
                    ForEach(sideDirections, id: \.self) { Text($0) }
                }
                .pickerStyle(.menu)
            }
            GridRow {
                Text("To").bold()
                TextField("", value: $xVal2, formatter: NumberFormatter())
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                Text(unit)
                Picker("", selection: $xDir2) {
                    ForEach(sideDirections, id: \.self) { Text($0) }
                }
                .pickerStyle(.menu)
            }
            GridRow {
                Text("Slope").bold()
                TextField("", value: $yVal1, formatter: NumberFormatter())
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                Text(unit)
                Picker("", selection: $yDir1) {
                    ForEach(slopeDirections, id: \.self) { Text($0) }
                }
                .pickerStyle(.menu)
            }
            GridRow {
                Text("To").bold()
                TextField("", value: $yVal2, formatter: NumberFormatter())
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                Text(unit)
                Picker("", selection: $yDir2) {
                    ForEach(slopeDirections, id: \.self) { Text($0) }
                }
                .pickerStyle(.menu)
            }
        }
        .font(.footnote)
    }
} 