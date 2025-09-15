import SwiftUI
import CoreData

/**
 A SwiftUI view for inputting and managing the preshot details of a golf shot.
 This form allows users to add, edit, and delete `ShotAttribute`s specifically categorized as 'Preshot'.
 It operates within a temporary Core Data context for isolated editing.
 */
struct PreshotFormView: View {
    /// The `Shot` object whose attributes are being edited. Observed for changes.
    @ObservedObject var shot: Shot
    /// The temporary Core Data context used for editing shot attributes.
    var temporaryContext: NSManagedObjectContext

    // Fetch request to get all owned clubs, sorted by their defined order.
    @FetchRequest(
        sortDescriptors: [
            NSSortDescriptor(keyPath: \Club.club_type, ascending: true),
            NSSortDescriptor(keyPath: \Club.order, ascending: true)
        ],
        predicate: NSPredicate(format: "is_owned == true"),
        animation: .default)
    private var ownedClubs: FetchedResults<Club>
    
    // Fetch request for active custom attributes in the "Preshot" location.
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \CustomAttribute.order, ascending: true)],
        predicate: NSPredicate(format: "is_active == true AND location == 0"),
        animation: .default)
    private var customAttributes: FetchedResults<CustomAttribute>

    // Fetch request to get all owned putters, sorted by their defined order.
    @FetchRequest(
        sortDescriptors: [
            NSSortDescriptor(keyPath: \Club.club_type, ascending: true),
            NSSortDescriptor(keyPath: \Club.order, ascending: true)
        ],
        predicate: NSPredicate(format: "is_owned == true AND club_type == %d", ClubType.putter)
    )
    private var ownedPutters: FetchedResults<Club>
    
    // Computed property to filter custom attributes based on shot type
    private var filteredCustomAttributes: [CustomAttribute] {
        return customAttributes.filter { attribute in
            attribute.isEnabledForShotType(shot.type)
        }
    }
    
    // State to hold the selected club's ID. We use the ID to avoid passing managed objects directly.
    @State private var selectedClubID: NSManagedObjectID?
    @AppStorage("lastUsedPutterID") private var lastUsedPutterID: String?

    
    // State for Putter distance entry
    @State private var putterFeet: Int16 = 10
    @State private var putterInches: Int16 = 0
    @FocusState private var inchesFieldIsFocused: Bool
    
    // State for Target Height entry
    @State private var heightAmount: Int16 = 0
    @State private var isUphill: Bool = true

    // Enum-like struct for Lie Types for clarity
    private struct LieType {
        static let tee: Int16 = 0
        static let fairway: Int16 = 1
        static let rough: Int16 = 2
        static let sand: Int16 = 3
        static let penaltyArea: Int16 = 4
        static let green: Int16 = 5
        static let deepRough: Int16 = 6
        static let bare: Int16 = 7
    }

    // Define the grid layout for the hole picker
    private let columns: [GridItem] = Array(repeating: .init(.flexible()), count: 9)

    var body: some View {
        let isPuttingShot = shot.type == ShotType.putt
        let isChippingShot = shot.type == ShotType.chip
        Form {
            if isPuttingShot {
                // MARK: - Putter-Specific UI
                
                // Only show the Hole section if it's not a practice round
                if shot.game?.category != GameCategory.rangeSession && shot.game?.category != GameCategory.puttingGreen && shot.game?.category != GameCategory.chippingPractice && shot.game?.category != GameCategory.wedgeSession {
                    holePickerSection
                }

                if ownedPutters.count > 1 {
                    Section("Putter") {
                        Picker("Select Putter", selection: $selectedClubID) {
                            ForEach(ownedPutters) { putter in
                                Text(putter.name ?? "Unknown Putter").tag(putter.objectID as NSManagedObjectID?)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }
                
                Section("Target") {
                    // Distance Input
                    HStack {
                        Text("Distance")
                        Spacer()
                        SelectAllTextField(value: $putterFeet)
                            .frame(width: 50)
                        Text("ft")
                        SelectAllTextField(value: $putterInches)
                            .frame(width: 50)
                            .focused($inchesFieldIsFocused)
                        Text("in")
                    }
                    .onChange(of: putterFeet) { updateTotalInches() }
                    .onChange(of: putterInches) { updateTotalInches() }
                    .onChange(of: inchesFieldIsFocused) {
                        if !inchesFieldIsFocused {
                            normalizeInches()
                        }
                    }
                    
                    // Stepper for Break (Left/Right)
                    SymmetricalStepperView(
                        title: "Break",
                        value: $shot.putt_break,
                        unit: "%",
                        negativeLabel: "Left",
                        positiveLabel: "Right"
                    )

                    // Stepper for Slope (Uphill/Downhill)
                    SymmetricalStepperView(
                        title: "Slope",
                        value: $shot.putt_slope,
                        unit: "%",
                        negativeLabel: "Downhill",
                        positiveLabel: "Uphill",
                        decrementIcon: "arrow.up.circle",
                        incrementIcon: "arrow.down.circle",
                        reversed: true
                    )
                }
                .onAppear {
                    // When the putter view appears, set the lie type to green
                    // and initialize the distance fields from the shot's stored value.
                    shot.lie_type = LieType.green
                    let totalInches = shot.target_distance
                    putterFeet = totalInches / 12
                    putterInches = totalInches % 12

                    // Set the initial putter selection
                    if let club = shot.club {
                        selectedClubID = club.objectID
                    } else if let lastPutterIDString = lastUsedPutterID,
                              let url = URL(string: lastPutterIDString),
                              let clubID = temporaryContext.persistentStoreCoordinator?.managedObjectID(forURIRepresentation: url) {
                        selectedClubID = clubID
                        updateClub()
                    } else if let firstPutter = ownedPutters.first {
                        selectedClubID = firstPutter.objectID
                        updateClub()
                    }
                }
                
            } else if isChippingShot {
                // MARK: - Chip-Specific UI
                
                // Only show the Hole section if it's not a practice round
                if shot.game?.category != GameCategory.rangeSession && shot.game?.category != GameCategory.puttingGreen && shot.game?.category != GameCategory.chippingPractice && shot.game?.category != GameCategory.wedgeSession {
                    holePickerSection
                }
                
                Section("Club") {
                    Picker("Select Club", selection: $selectedClubID) {
                        Text("None").tag(nil as NSManagedObjectID?)
                        ForEach(ownedClubs) { club in
                            Text(club.name ?? "Unknown Club").tag(club.objectID as NSManagedObjectID?)
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: selectedClubID) {
                        updateClub()
                        updateShotType()
                    }
                }
                
                Section("Lie") {
                    Picker("Type", selection: $shot.lie_type) {
                        Text("Tee").tag(LieType.tee)
                        Text("Fairway").tag(LieType.fairway)
                        Text("Rough").tag(LieType.rough)
                        Text("Sand").tag(LieType.sand)
                        Text("Deep Rough").tag(LieType.deepRough)
                        Text("Bare").tag(LieType.bare)
                        Text("Penalty Area").tag(LieType.penaltyArea)
                        Text("Green").tag(LieType.green)
                    }
                    .pickerStyle(.menu)
                    
                    SymmetricalStepperView(
                        title: "Side",
                        value: $shot.lie_side,
                        unit: "%",
                        negativeLabel: "Left",
                        positiveLabel: "Right"
                    )
                    
                    SymmetricalStepperView(
                        title: "Slope",
                        value: $shot.lie_updown,
                        unit: "%",
                        negativeLabel: "Downhill",
                        positiveLabel: "Uphill",
                        decrementIcon: "arrow.up.circle",
                        incrementIcon: "arrow.down.circle",
                        reversed: true
                    )
                }
                
                Section("Green") {
                    // Distance to green
                    StepperInputView(title: "Distance to Green", value: $shot.chip_distance_to_green, unit: "ft")
                    
                    // Distance from green edge to hole
                    StepperInputView(title: "Green to Hole", value: $shot.chip_distance_green_to_hole, unit: "ft")
                    
                    // Break (Left/Right)
                    SymmetricalStepperView(
                        title: "Break",
                        value: $shot.putt_break,
                        unit: "%",
                        negativeLabel: "Left",
                        positiveLabel: "Right"
                    )

                    // Slope (Uphill/Downhill)
                    SymmetricalStepperView(
                        title: "Slope",
                        value: $shot.putt_slope,
                        unit: "%",
                        negativeLabel: "Downhill",
                        positiveLabel: "Uphill",
                        decrementIcon: "arrow.up.circle",
                        incrementIcon: "arrow.down.circle",
                        reversed: true
                    )
                    
                    // Elevation (Uphill/Downhill)
                    SymmetricalStepperView(
                        title: "Elevation",
                        value: $shot.target_height,
                        unit: "yds",
                        negativeLabel: "Downhill",
                        positiveLabel: "Uphill",
                        decrementIcon: "arrow.up.circle",
                        incrementIcon: "arrow.down.circle",
                        reversed: true
                    )
                }
                
            } else {
                // MARK: - Standard (Non-Putter) UI
                
                // Only show the Hole section if it's not a practice round
                if shot.game?.category != GameCategory.rangeSession && shot.game?.category != GameCategory.puttingGreen && shot.game?.category != GameCategory.chippingPractice && shot.game?.category != GameCategory.wedgeSession {
                    holePickerSection
                }
                
                Section("Club") {
                    Picker("Select Club", selection: $selectedClubID) {
                        Text("None").tag(nil as NSManagedObjectID?)
                        ForEach(ownedClubs) { club in
                            Text(club.name ?? "Unknown Club").tag(club.objectID as NSManagedObjectID?)
                        }
                    }
                    .pickerStyle(.menu) // A compact dropdown style
                    .onChange(of: selectedClubID) {
                        updateClub()
                        updateShotType()
                    }
                }
                
                Section("Lie") {
                    Picker("Type", selection: $shot.lie_type) {
                        Text("Tee").tag(LieType.tee)
                        Text("Fairway").tag(LieType.fairway)
                        Text("Rough").tag(LieType.rough)
                        Text("Sand").tag(LieType.sand)
                        Text("Deep Rough").tag(LieType.deepRough)
                        Text("Bare").tag(LieType.bare)
                        Text("Penalty Area").tag(LieType.penaltyArea)
                        Text("Green").tag(LieType.green)
                    }
                    .pickerStyle(.menu)
                    
                    SymmetricalStepperView(
                        title: "Side",
                        value: $shot.lie_side,
                        unit: "%",
                        negativeLabel: "Left",
                        positiveLabel: "Right"
                    )
                    
                    SymmetricalStepperView(
                        title: "Slope",
                        value: $shot.lie_updown,
                        unit: "%",
                        negativeLabel: "Downhill",
                        positiveLabel: "Uphill",
                        decrementIcon: "arrow.up.circle",
                        incrementIcon: "arrow.down.circle",
                        reversed: true
                    )
                }
                
                // Only show Target section if a club is selected
                if let clubID = selectedClubID, let _ = temporaryContext.object(with: clubID) as? Club {
                    // This section is intentionally left out for the Putter in this logic branch
                    // because `isPuttingShot` is false.
                    Section("Target") {
                        // Show distance for all non-drive shots.
                        // A drive is type 0 (full shot) AND the club is a driver.
                        if !(shot.type == ShotType.fullShot && shot.club?.club_type == ClubType.driver) {
                            StepperInputView(title: "Distance", value: $shot.target_distance, unit: "yds")
                        }
                        
                        // Target Height for other clubs (including Driver)
                        HStack {
                            Text("Height")
                            Spacer()

                            Button(action: { moveHeightUp() }) {
                                Image(systemName: "arrow.up.circle")
                            }
                            .buttonStyle(.plain)

                            SelectAllTextField(value: $heightAmount)
                                .frame(width: 40)
                            
                            Text("yds")

                            Picker("", selection: $isUphill) {
                                Text("Uphill").tag(true)
                                Text("Downhill").tag(false)
                            }
                            .pickerStyle(.menu)
                            .labelsHidden()
                            .fixedSize()

                            Button(action: { moveHeightDown() }) {
                                Image(systemName: "arrow.down.circle")
                            }
                            .buttonStyle(.plain)
                        }
                        
                        // Wind Controls
                        HStack {
                            Text("Wind Speed")
                            Spacer()
                            Button(action: { shot.target_wind_speed -= 1 }) {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.plain)
                            
                            SelectAllTextField(value: $shot.target_wind_speed)
                                .frame(width: 60)
                                
                            Text("mph")
                            
                            Button(action: { shot.target_wind_speed += 1 }) {
                                Image(systemName: "plus.circle")
                            }
                            .buttonStyle(.plain)
                        }
                        Picker("Direction", selection: $shot.target_wind_direction) {
                            Text("Downwind").tag(Int16(0))
                            Text("Headwind").tag(Int16(1))
                            Text("Left").tag(Int16(2))
                            Text("Right").tag(Int16(3))
                        }
                        .pickerStyle(.segmented)
                    }
                }
                
            }
            
            // CUSTOM FIELDS SECTION - ALWAYS SHOW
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
        .onAppear {
            if !isPuttingShot {
                setupInitialHeight()
                
                // Set the initial club selection if a club is already associated with the shot.
                if let club = shot.club {
                    selectedClubID = club.objectID
                }
            }
        }
        .onChange(of: selectedClubID) {
            updateClub()
            if isPuttingShot {
                if let clubID = selectedClubID {
                    lastUsedPutterID = clubID.uriRepresentation().absoluteString
                }
            } else {
                updateShotType()
            }
        }
        .onChange(of: heightAmount) {
            if !isPuttingShot {
                updateTargetHeight()
            }
        }
        .onChange(of: isUphill) {
            if !isPuttingShot {
                updateTargetHeight()
            }
        }
    }

    private func moveHeightUp() {
        if isUphill {
            heightAmount += 1
        } else {
            heightAmount -= 1
            if heightAmount <= 0 {
                isUphill = true
                heightAmount = abs(heightAmount)
            }
        }
    }

    private func moveHeightDown() {
        if isUphill {
            heightAmount -= 1
            if heightAmount < 0 {
                isUphill = false
                heightAmount = abs(heightAmount)
            }
        } else {
            heightAmount += 1
        }
    }

    private func formattedHeightText() -> String {
        let direction = isUphill ? "Uphill" : "Downhill"
        return "\(heightAmount) yds \(direction)"
    }

    private func updateShotType() {
        if let clubID = selectedClubID,
           let club = temporaryContext.object(with: clubID) as? Club,
           club.club_type == ClubType.driver,
           shot.lie_type == LieType.tee {
            shot.type = ShotType.fullShot // Drive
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

    /**
     Updates the shot's associated club based on the picker's selection.
     */
    private func updateClub() {
        if let clubID = selectedClubID {
            if let clubInContext = temporaryContext.object(with: clubID) as? Club {
                shot.club = clubInContext
                
                // Set the lie type and default distance based on the selected club.
                if clubInContext.club_type == ClubType.driver {
                    shot.lie_type = LieType.tee
                    
                    // Default to the most recent distance with this club, fallback to average, then to a hardcoded default.
                    let defaultDistance = clubInContext.getMostRecentDistance(context: temporaryContext) ?? clubInContext.getAverageDistance(context: temporaryContext) ?? 250
                    
                    // Only set the default if the user hasn't already entered a value.
                    if shot.target_distance == 0 {
                        shot.target_distance = defaultDistance
                    }
                    if shot.result_distance == 0 {
                        shot.result_distance = defaultDistance
                    }
                } else if clubInContext.club_type == ClubType.putter {
                    shot.lie_type = LieType.green
                    // Only set the default distance if one hasn't been set already (e.g., by the post-putt logic)
                    if shot.target_distance == 0 {
                        putterFeet = 10
                        putterInches = 0
                        updateTotalInches()
                    }
                }
            }
        } else {
            shot.club = nil // If 'None' is selected, clear the relationship.
        }
    }

    /**
     Updates the shot's `target_height` based on the UI state (`displayHeight` and `isUphill`).
     */
    private func updateTargetHeight() {
        shot.target_height = isUphill ? heightAmount : -heightAmount
    }
    
    /**
     Initializes the local state for target height from the shot's persisted value.
     */
    private func setupInitialHeight() {
        isUphill = shot.target_height >= 0
        heightAmount = abs(shot.target_height)
    }

    /**
     Calculates the total inches from feet and inches and updates the shot's target_distance.
     */
    private func updateTotalInches() {
        shot.target_distance = (putterFeet * 12) + putterInches
    }
    
    /**
     Normalizes the inches value for Putter distance. If inches are 12 or more, converts them to feet and inches.
     This is triggered when the inches input field loses focus.
     */
    private func normalizeInches() {
        if putterInches >= 12 {
            let feetFromInches = putterInches / 12
            let remainingInches = putterInches % 12
            
            putterFeet += feetFromInches
            putterInches = remainingInches
        }
    }
    
    // Extracted hole picker section to a computed property to aid compiler type-checking.
    private var holePickerSection: some View {
        Section("Hole") {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(1...18, id: \.self) { holeNumber in
                    Button(action: {
                        shot.hole = Int16(holeNumber)
                    }) {
                        Text("\(holeNumber)")
                            .frame(maxWidth: .infinity, minHeight: 30)
                            .background(shot.hole == holeNumber ? Color.accentColor : Color(.systemGray5))
                            .foregroundColor(shot.hole == holeNumber ? .white : .primary)
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain) // Ensures the button's content is tappable
                }
            }
        }
    }
}

/// Preview provider for PreshotFormView.
#Preview {
    let result = PersistenceController(inMemory: true)
    let viewContext = result.container.viewContext

    // Setup dummy Game and Shot for preview purposes.
    let game = Game(context: viewContext)
    game.created_on = Date()

    let shot = Shot(context: viewContext)
    shot.created_on = Date()
    shot.game = game

    return PreshotFormView(shot: shot, temporaryContext: viewContext)
} 
