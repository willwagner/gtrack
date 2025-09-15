import SwiftUI
import CoreData

/**
 A view for adding a new custom golf club to Core Data.
 It allows the user to input a name for the new club.
 */
struct NewClubView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) var dismiss

    @State private var clubName: String = ""
    @State private var clubType: Int16 = ClubType.iron

    var body: some View {
        NavigationView {
            Form {
                Section("New Club Details") {
                    TextField("Club Name", text: $clubName)
                    Picker("Club Type", selection: $clubType) {
                        Text("Driver").tag(ClubType.driver)
                        Text("Wood").tag(ClubType.wood)
                        Text("Iron").tag(ClubType.iron)
                        Text("Wedge").tag(ClubType.wedge)
                        Text("Putter").tag(ClubType.putter)
                    }
                }
            }
            .navigationTitle("Add Custom Club")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveClub()
                        dismiss()
                    }
                    .disabled(clubName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) // Disable save if name is empty
                }
            }
        }
    }

    /// Saves the new custom golf club to Core Data.
    private func saveClub() {
        let newClub = Club(context: viewContext)
        newClub.id = UUID()
        newClub.name = clubName.trimmingCharacters(in: .whitespacesAndNewlines)
        newClub.club_type = clubType
        newClub.is_custom = true
        newClub.is_owned = true // Assume custom clubs are owned by default
        
        // Find the maximum 'order' among existing clubs and add 1 for the new club.
        let fetchRequest: NSFetchRequest<Club> = Club.fetchRequest()
        fetchRequest.sortDescriptors = [NSSortDescriptor(keyPath: \Club.order, ascending: false)]
        fetchRequest.fetchLimit = 1
        
        do {
            let existingClubs = try viewContext.fetch(fetchRequest)
            let maxOrder = existingClubs.first?.order ?? -1
            newClub.order = maxOrder + 1
            
            try viewContext.save()
            print("Custom club '\(newClub.name ?? "")' saved successfully.")
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error saving custom club: \(nsError), \(nsError.userInfo)")
        }
    }
}

/// Preview provider for NewClubView.
#Preview {
    NewClubView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
} 
