import SwiftUI
import CoreData

struct EditChartBuilderItemView: View {
    var item: ChartBuilderItem
    let chartType: ChartType
    @Environment(\.dismiss) var dismiss
    var onSave: ((ChartBuilderItem) -> Void)?
    
    @StateObject private var tempItem: ChartBuilderItem
    
    init(item: ChartBuilderItem, chartType: ChartType, onSave: ((ChartBuilderItem) -> Void)? = nil) {
        self.item = item
        self.chartType = chartType
        self.onSave = onSave
        _tempItem = StateObject(wrappedValue: ChartBuilderItem(
            field: item.field,
            value: item.value,
            chartType: chartType
        ))
    }
    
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

    private let columns: [GridItem] = Array(repeating: .init(.flexible()), count: 3)
    private let categories = FieldCategory.allCategories
    @State private var showingPutterSelection = false

    var body: some View {
        NavigationView {
            Form {
                fieldSelectionGrid
                tempItem.valueView(for: $tempItem.value, clubs: clubs, courses: courses)
            }
            .navigationTitle("Edit Filter")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        item.field = tempItem.field
                        item.value = tempItem.value
                        onSave?(item)
                        dismiss()
                    }
                    .disabled(!tempItem.isInputValid(value: tempItem.value))
                }
            }
        }
    }

    @ViewBuilder
    private var fieldSelectionGrid: some View {
        ForEach(categories, id: \.self) { category in
            if category == FieldCategory.custom {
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
                switch field.valueType {
                case .string: tempItem.value = .string("")
                case .range: tempItem.value = .range(0, 100)
                case .dateRange: tempItem.value = .dateRange(Date(), Date())
                case .pointRange: tempItem.value = .pointRange(CodablePointRange(xMin: 0, yMin: 0, xMax: 0, yMax: 0))
                }
            }
    }
} 
 