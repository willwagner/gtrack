import SwiftUI
import CoreData

struct CustomAttributeDetailView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @ObservedObject var attribute: CustomAttribute
    
    // Local state for editing to avoid direct modification of the managed object
    @State private var name: String
    @State private var location: Int16
    @State private var type: Int16
    @State private var units: String
    @State private var selectedShotTypes: Set<Int16>
    @State private var newOptionName = ""
    @State private var showingAddOptionAlert = false
    @State private var options: [AttributeOption] = []

    init(attribute: CustomAttribute) {
        self.attribute = attribute
        _name = State(initialValue: attribute.name ?? "")
        _location = State(initialValue: attribute.location)
        _type = State(initialValue: attribute.type)
        _units = State(initialValue: attribute.units ?? "")
        
        // Parse enabled shot types from JSON string
        var initialShotTypes: Set<Int16> = [ShotType.fullShot, ShotType.approach, ShotType.chip, ShotType.putt, ShotType.wedge] // Default to all
        if let enabledShotTypes = attribute.enabledShotTypes,
           !enabledShotTypes.isEmpty,
           let data = enabledShotTypes.data(using: .utf8),
           let shotTypesArray = try? JSONDecoder().decode([Int16].self, from: data) {
            initialShotTypes = Set(shotTypesArray)
        }
        _selectedShotTypes = State(initialValue: initialShotTypes)
        
        // Load existing options
        var initialOptions: [AttributeOption] = []
        if let existingOptions = attribute.options as? Set<AttributeOption> {
            initialOptions = Array(existingOptions).sorted(by: { $0.order < $1.order })
        }
        _options = State(initialValue: initialOptions)
    }

    var body: some View {
        Form {
            Section("Field Details") {
                TextField("Name", text: $name)
                
                Picker("Input Type", selection: $type) {
                    Text("Number").tag(Int16(0))
                    Text("Picker").tag(Int16(1))
                }
                .pickerStyle(.segmented)

                if type == 0 { // Number type
                    TextField("Units (e.g., yds, mph)", text: $units)
                }
            }
            
            if type == 1 { // Picker type
                Section("Options") {
                    ForEach(options, id: \.self) { option in
                        HStack {
                            Text(option.name ?? "")
                            Spacer()
                            Button("Delete") {
                                if let index = options.firstIndex(of: option) {
                                    options.remove(at: index)
                                }
                            }
                            .foregroundColor(.red)
                        }
                    }
                    .onDelete(perform: deleteOptions)
                    
                    Button("Add Option") {
                        newOptionName = ""
                        showingAddOptionAlert = true
                    }
                    .foregroundColor(.blue)
                }
            }
            
            Section("Show Field") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Show this field for:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Toggle(ShotTypeDisplay.drive, isOn: Binding(
                        get: { selectedShotTypes.contains(ShotType.fullShot) },
                        set: { isOn in
                            if isOn {
                                selectedShotTypes.insert(ShotType.fullShot)
                            } else {
                                selectedShotTypes.remove(ShotType.fullShot)
                            }
                        }
                    ))
                    
                    Toggle(ShotTypeDisplay.approach, isOn: Binding(
                        get: { selectedShotTypes.contains(ShotType.approach) },
                        set: { isOn in
                            if isOn {
                                selectedShotTypes.insert(ShotType.approach)
                            } else {
                                selectedShotTypes.remove(ShotType.approach)
                            }
                        }
                    ))
                    
                    Toggle(ShotTypeDisplay.chip, isOn: Binding(
                        get: { selectedShotTypes.contains(ShotType.chip) },
                        set: { isOn in
                            if isOn {
                                selectedShotTypes.insert(ShotType.chip)
                            } else {
                                selectedShotTypes.remove(ShotType.chip)
                            }
                        }
                    ))
                    
                    Toggle(ShotTypeDisplay.putt, isOn: Binding(
                        get: { selectedShotTypes.contains(ShotType.putt) },
                        set: { isOn in
                            if isOn {
                                selectedShotTypes.insert(ShotType.putt)
                            } else {
                                selectedShotTypes.remove(ShotType.putt)
                            }
                        }
                    ))
                    
                    Toggle(ShotTypeDisplay.wedge, isOn: Binding(
                        get: { selectedShotTypes.contains(ShotType.wedge) },
                        set: { isOn in
                            if isOn {
                                selectedShotTypes.insert(ShotType.wedge)
                            } else {
                                selectedShotTypes.remove(ShotType.wedge)
                            }
                        }
                    ))
                }
                
                Picker("Location", selection: $location) {
                    Text("Pre-Shot").tag(Int16(0))
                    Text("Post-Shot").tag(Int16(1))
                }
                .pickerStyle(.segmented)
            }
        }
        .navigationTitle("Edit Field")
        .onDisappear(perform: saveChanges)
        .alert("Add Option", isPresented: $showingAddOptionAlert) {
            TextField("Option Name", text: $newOptionName)
            Button("Cancel", role: .cancel) { }
            Button("Add") {
                if !newOptionName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let newOption = AttributeOption(context: viewContext)
                    newOption.id = UUID()
                    newOption.name = newOptionName.trimmingCharacters(in: .whitespacesAndNewlines)
                    newOption.order = Int16(options.count)
                    options.append(newOption)
                }
            }
        } message: {
            Text("Enter the name for the new option")
        }
    }
    
    private func deleteOptions(offsets: IndexSet) {
        withAnimation {
            offsets.map { options[$0] }.forEach(viewContext.delete)
            options.remove(atOffsets: offsets)
        }
    }

    private func saveChanges() {
        attribute.name = name
        attribute.location = location
        attribute.type = type
        
        // Convert selected shot types to JSON string
        let shotTypesArray = Array(selectedShotTypes).sorted()
        if let jsonData = try? JSONEncoder().encode(shotTypesArray) {
            attribute.enabledShotTypes = String(data: jsonData, encoding: .utf8)
        }
        
        if type == 0 {
            attribute.units = units
        } else {
            attribute.units = nil // Clear units if switched to Picker type
        }
        
        // Save options for picker type
        if type == 1 {
            attribute.options = NSSet(array: options)
        } else {
            attribute.options = nil // Clear options if switched to Number type
        }
        
        do {
            try viewContext.save()
        } catch {
            let nsError = error as NSError
            print("Error saving custom attribute: \(nsError), \(nsError.userInfo)")
        }
    }
    
    // Other functions (addOption, deleteOption) would go here...
}

// Preview would need adjustment to work with the initializer.
#Preview {
    let context = PersistenceController.preview.container.viewContext
    let newAttribute = CustomAttribute(context: context)
    newAttribute.name = "Carry Distance"
    newAttribute.type = 0
    newAttribute.location = 0
    return NavigationView {
        CustomAttributeDetailView(attribute: newAttribute)
            .environment(\.managedObjectContext, context)
    }
} 