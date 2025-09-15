import SwiftUI
import CoreData

struct ClubSelectionView: View {
    var isPresentedInOnboarding: Bool = false
    
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    @FetchRequest(
        sortDescriptors: [
            NSSortDescriptor(keyPath: \Club.club_type, ascending: true),
            NSSortDescriptor(keyPath: \Club.order, ascending: true)
        ],
        animation: .default)
    private var golfClubs: FetchedResults<Club>

    @State private var showingAddClubSheet = false

    var body: some View {
        List {
            Section(header: Text("My Clubs")) {
                ForEach(golfClubs) { club in
                    Toggle(club.name ?? "Unknown Club", isOn: Binding(
                        get: { club.is_owned },
                        set: { newValue in
                            club.is_owned = newValue
                            do {
                                try viewContext.save()
                            } catch {
                                let nsError = error as NSError
                                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
                            }
                        }
                    ))
                }
            }
        }
        .if(!isPresentedInOnboarding) { view in
            view.navigationTitle("Pick Clubs")
        }
        .toolbar {
            if !isPresentedInOnboarding {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: {
                    showingAddClubSheet = true
                }) {
                    Label("Add Custom Club", systemImage: "plus.circle.fill")
                }
            }
        }
        .sheet(isPresented: $showingAddClubSheet) {
            NewClubView()
        }
    }
}

extension View {
    @ViewBuilder func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}

#Preview {
    ClubSelectionView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
} 