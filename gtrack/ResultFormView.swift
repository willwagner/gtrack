import SwiftUI
import CoreData

struct ResultFormView: View {
    @ObservedObject var shot: Shot
    var temporaryContext: NSManagedObjectContext

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \CustomAttribute.order, ascending: true)],
        predicate: NSPredicate(format: "is_active == true AND location == 1"),
        animation: .default)
    private var customAttributes: FetchedResults<CustomAttribute>
    
    private var filteredCustomAttributes: [CustomAttribute] {
        return customAttributes.filter { attribute in
            attribute.isEnabledForShotType(shot.type)
        }
    }
    
    private static var lastLateralDirection: Int16 = 1 // Default to Right

    @State private var lateralMissAmount: Int16 = 0
    @State private var lateralDirection: Int16 = 1 // 1 for Right, -1 for Left
    
    @State private var puttIsHoled: Bool = false
    @State private var chipIsHoled: Bool = false

    var body: some View {
        let isPutter = shot.type == ShotType.putt
        
        Form {
            if isPutter {
                puttingResultSection
            } else {
                standardResultSection
            }
            
            // Only show the rest of the form if the shot was well-hit
            if shot.outcome == 1 {
                if !isPutter {
                    shotShapeSection
                }
                mentalChecklistSection
                customFieldsSection
            }
        }
        .onAppear {
            if shot.isInserted {
                shot.outcome = 1
            }

            if isPutter {
                // The `shot` object has already been pre-filled with defaults from the ShotDefaultsManager.
                // The state of the toggle should be derived directly from that data, not assumed.
                self.puttIsHoled = shot.result_distance == 0
            }
            if shot.type == ShotType.chip {
                if shot.isInserted {
                    self.chipIsHoled = false
                } else {
                    self.chipIsHoled = shot.result_side == 0 && shot.result_updown == 0
                }
            }
            setupInitialLateralState()
            
            if shot.club?.name == "Driver" {
                shot.result_updown = 0
            }
        }
        .onChange(of: shot.result_updown) { updateDistances() }
        .onChange(of: shot.result_side) { updateDistances() }
        .onChange(of: puttIsHoled) {
            if puttIsHoled {
                shot.result_side = 0
                shot.result_updown = 0
                shot.result_distance = 0
            }
        }
        .onChange(of: chipIsHoled) {
            if chipIsHoled {
                shot.result_side = 0
                shot.result_updown = 0
            }
        }
        .onChange(of: lateralMissAmount) { updateResultSide() }
        .onChange(of: lateralDirection) { updateResultSide() }
    }

    // MARK: - View Sections

    private var standardResultSection: some View {
        Section("Result") {
            Picker("Quality", selection: $shot.outcome) {
                Text("Mis-hit").tag(Int16(0))
                Text("Hit well").tag(Int16(1))
            }
            .pickerStyle(.segmented)
            
            if shot.outcome == 1 {
                if shot.type == ShotType.chip {
                    Picker("Outcome", selection: $chipIsHoled) {
                        Text("Made it").tag(true)
                        Text("Missed it").tag(false)
                    }
                    .pickerStyle(.segmented)

                    if !chipIsHoled {
                        SymmetricalStepperView(
                           title: "Long/Short",
                           value: $shot.result_updown,
                           unit: "ft",
                           negativeLabel: "Short",
                           positiveLabel: "Long",
                           decrementIcon: "arrow.down.circle",
                           incrementIcon: "arrow.up.circle"
                       )
                       
                         SymmetricalStepperView(
                            title: "Left/Right",
                            value: $shot.result_side,
                            unit: "ft",
                            negativeLabel: "Left",
                            positiveLabel: "Right"
                        )
                    }
                } else {
                    // For a Drive (Full Shot + Driver), we want the user to input the total distance.
                    if shot.type == ShotType.fullShot || shot.type == ShotType.approach {
                        StepperInputView(title: "Actual Distance", value: $shot.result_distance, unit: "yds")
                    } else {
                        // For other shots (e.g., pitch, punch), we want the user to input how far they missed by.
                        SymmetricalStepperView(
                            title: "Long/Short",
                            value: $shot.result_updown,
                            unit: "yds",
                            negativeLabel: "Short",
                            positiveLabel: "Long",
                            decrementIcon: "arrow.down.circle",
                            incrementIcon: "arrow.up.circle"
                        )
                    }
                    
                    HStack {
                        Text("Lateral")
                        Spacer()
                        
                        Button(action: { decrementLateral() }) {
                            Image(systemName: "arrow.left.circle")
                        }
                        .buttonStyle(.plain)
                        
                        SelectAllTextField(value: $lateralMissAmount)
                            .frame(width: 40)
                        
                        Text("yds")
                        
                        Picker("", selection: $lateralDirection) {
                            Text("Left").tag(Int16(-1))
                            Text("Right").tag(Int16(1))
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .fixedSize()

                        Button(action: { incrementLateral() }) {
                            Image(systemName: "arrow.right.circle")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var puttingResultSection: some View {
        Section("Result") {
            Picker("Outcome", selection: $puttIsHoled) {
                Text("Made it").tag(true)
                Text("Missed it").tag(false)
            }
            .pickerStyle(.segmented)

            if !puttIsHoled {
                SymmetricalStepperView(
                    title: "Distance",
                    value: $shot.result_updown,
                    unit: "in",
                    negativeLabel: "Short",
                    positiveLabel: "Past",
                    decrementIcon: "arrow.down.circle",
                    incrementIcon: "arrow.up.circle"
                )
                SymmetricalStepperView(
                    title: "Side",
                    value: $shot.result_side,
                    unit: "in",
                    negativeLabel: "Left",
                    positiveLabel: "Right"
                )
            }
        }
    }
    
    private var shotShapeSection: some View {
        Section("Details") {
            Picker("Shape", selection: $shot.result_shape) {
                Text("Draw").tag(Int16(0))
                Text("Straight").tag(Int16(1))
                Text("Fade").tag(Int16(2))
            }
            .pickerStyle(.segmented)

            Picker("Heel/Toe", selection: $shot.strike_side) {
                Text("Heel").tag(Int16(-1))
                Text("Center").tag(Int16(0))
                Text("Toe").tag(Int16(1))
            }
            .pickerStyle(.segmented)
            
            Picker("Fat/Thin", selection: $shot.strike_updown) {
                Text("Fat").tag(Int16(-1))
                Text("Center").tag(Int16(0))
                Text("Thin").tag(Int16(1))
            }
            .pickerStyle(.segmented)
        }
    }

    @ViewBuilder
    private var mentalChecklistSection: some View {
        Section("Mental Checklist") {
            Picker("Plan", selection: $shot.mental_plan) {
                Text("Poorly Planned").tag(Int16(1))
                Text("Average").tag(Int16(2))
                Text("Well Planned").tag(Int16(3))
            }
            .pickerStyle(.segmented)
            
            Picker("Commitment", selection: $shot.mental_commit) {
                Text("Uncommitted").tag(Int16(1))
                Text("Average").tag(Int16(2))
                Text("Committed").tag(Int16(3))
            }
            .pickerStyle(.segmented)
            
            Picker("Focus", selection: $shot.mental_focus) {
                Text("Unfocused").tag(Int16(1))
                Text("Average").tag(Int16(2))
                Text("Focused").tag(Int16(3))
            }
            .pickerStyle(.segmented)
        }
    }
    
    @ViewBuilder
    private var customFieldsSection: some View {
        if !filteredCustomAttributes.isEmpty {
            Section("Custom Fields") {
                ForEach(filteredCustomAttributes) { customAttr in
                    CustomAttributeInputView(
                        customAttribute: customAttr,
                        value: bindingFor(customAttribute: customAttr)
                    )
                }
            }
        }
    }
    
    // MARK: - Helper Functions

    private func setupInitialLateralState() {
        if shot.result_side < 0 {
            lateralDirection = -1
            lateralMissAmount = abs(shot.result_side)
        } else if shot.result_side > 0 {
            lateralDirection = 1
            lateralMissAmount = shot.result_side
        } else {
            lateralDirection = ResultFormView.lastLateralDirection
            lateralMissAmount = 0
        }
    }
    
    private func updateResultSide() {
        shot.result_side = lateralMissAmount * lateralDirection
        ResultFormView.lastLateralDirection = lateralDirection
    }

    private func updateDistances() {
        // For putts and chips, result_distance is the remaining distance to the hole.
        if shot.type == ShotType.putt || shot.type == ShotType.chip {
            shot.result_distance = Int16(round(sqrt(pow(Double(shot.result_updown), 2) + pow(Double(shot.result_side), 2))))
        } 
        // For other shots, result_distance is the total distance the ball traveled.
        else if shot.type != ShotType.approach && shot.type != ShotType.fullShot {
            shot.result_distance = shot.target_distance + shot.result_updown
        }
    }

    private func incrementLateral() {
        if lateralDirection == 1 {
            lateralMissAmount += 1
        } else {
            lateralMissAmount -= 1
            if lateralMissAmount < 0 {
                lateralDirection = 1
                lateralMissAmount = abs(lateralMissAmount)
            }
        }
    }

    private func decrementLateral() {
        if lateralDirection == -1 {
            lateralMissAmount += 1
        } else {
            lateralMissAmount -= 1
            if lateralMissAmount < 0 {
                lateralDirection = -1
                lateralMissAmount = abs(lateralMissAmount)
            }
        }
    }

    private func bindingFor(customAttribute: CustomAttribute) -> Binding<Int16> {
        return Binding(
            get: {
                if let tempCustomAttribute = temporaryContext.object(with: customAttribute.objectID) as? CustomAttribute {
                    if let values = shot.attribute_values as? Set<ShotAttributeValue>,
                       let attributeValue = values.first(where: { $0.attribute == tempCustomAttribute }) {
                        if tempCustomAttribute.type == 0 { // Number
                            return attributeValue.numeric_value
                        } else { // Picker
                            return attributeValue.option_value?.order ?? 0
                        }
                    }
                }
                return 0
            },
            set: { newValue in
                if let tempCustomAttribute = temporaryContext.object(with: customAttribute.objectID) as? CustomAttribute {
                    if let values = shot.attribute_values as? Set<ShotAttributeValue>,
                       let attributeValue = values.first(where: { $0.attribute == tempCustomAttribute }) {
                        if tempCustomAttribute.type == 0 {
                            attributeValue.numeric_value = newValue
                        } else {
                            if let options = tempCustomAttribute.options as? Set<AttributeOption>,
                               let newOption = options.first(where: { $0.order == newValue }) {
                                attributeValue.option_value = newOption
                            } else {
                                attributeValue.option_value = nil
                            }
                        }
                    } else {
                        let newAttributeValue = ShotAttributeValue(context: temporaryContext)
                        newAttributeValue.attribute = tempCustomAttribute
                        if tempCustomAttribute.type == 0 {
                            newAttributeValue.numeric_value = newValue
                        } else {
                            if let options = tempCustomAttribute.options as? Set<AttributeOption>,
                               let newOption = options.first(where: { $0.order == newValue }) {
                                newAttributeValue.option_value = newOption
                            } else {
                                newAttributeValue.option_value = nil
                            }
                        }
                        shot.addToAttribute_values(newAttributeValue)
                    }
                }
            }
        )
    }

    private func updateActualDistance() {
        if shot.type == ShotType.putt || shot.type == ShotType.chip {
            shot.result_distance = Int16(round(sqrt(pow(Double(shot.result_updown), 2) + pow(Double(shot.result_side), 2))))
        }
    }
}

#Preview {
    let result = PersistenceController(inMemory: true)
    let viewContext = result.container.viewContext

    let game = Game(context: viewContext)
    game.created_on = Date()

    let shot = Shot(context: viewContext)
    shot.created_on = Date()
    shot.game = game

    return ResultFormView(shot: shot, temporaryContext: viewContext)
} 
