import SwiftUI
import CoreData

struct NewCustomAttributeView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var location: Int16 = 0 // 0 for Pre-shot, 1 for Post-shot
    @State private var type: Int16 = 0 // 0 for Number, 1 for Picker
    @State private var units: String = ""
    @State private var selectedShotTypes: Set<Int16> = [ShotType.fullShot, ShotType.approach, ShotType.chip, ShotType.putt, ShotType.wedge] // Default to all shot types
    @State private var newOptionName = ""
    @State private var showingAddOptionAlert = false
    @State private var options: [AttributeOption] = []

    var onSave: ((CustomAttribute) -> Void)?

    var body: some View {
        NavigationView {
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
            .navigationTitle("New Field")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: { dismiss() })
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: saveAttribute)
                        .disabled(name.isEmpty || selectedShotTypes.isEmpty)
                }
            }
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
    }
    
    private func saveAttribute() {
        let newAttribute = CustomAttribute(context: viewContext)
        newAttribute.id = UUID()
        newAttribute.created_on = Date()
        newAttribute.name = name
        newAttribute.location = location
        newAttribute.type = type
        newAttribute.is_active = true
        newAttribute.order = 0 // You might want a more robust ordering system later
        
        // Convert selected shot types to JSON string
        let shotTypesArray = Array(selectedShotTypes).sorted()
        if let jsonData = try? JSONEncoder().encode(shotTypesArray) {
            newAttribute.enabledShotTypes = String(data: jsonData, encoding: .utf8)
        }
        
        if type == 0 {
            newAttribute.units = units
        }
        
        // Save options for picker type
        if type == 1 {
            newAttribute.options = NSSet(array: options)
        }
        
        do {
            try viewContext.save()
            onSave?(newAttribute)
            dismiss()
        } catch {
            let nsError = error as NSError
            print("Error saving custom attribute: \(nsError), \(nsError.userInfo)")
        }
    }
    
    private func deleteOptions(offsets: IndexSet) {
        withAnimation {
            offsets.map { options[$0] }.forEach(viewContext.delete)
            options.remove(atOffsets: offsets)
        }
    }
}

#Preview {
    NewCustomAttributeView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
} 