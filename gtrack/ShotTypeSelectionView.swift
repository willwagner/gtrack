import SwiftUI
import CoreData

struct ShotTypeSelectionView: View {
    var previousShot: Shot? = nil
    var onShotTypeSelected: (ShotDefaults) -> Void
    var context: NSManagedObjectContext // Still need context for fetching club averages
    
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 20) {
                    // Drive
                    Button(action: {
                        let club = findClub(named: "Driver")
                        var avgDistance: Int16? = nil
                        if let driver = club {
                            avgDistance = driver.getAverageDistance(context: context)
                        }
                        let defaults = ShotDefaults(type: ShotType.fullShot, defaultClubName: "Driver", defaultLie: 0, defaultDistance: avgDistance)
                        onShotTypeSelected(defaults)
                    }) {
                        VStack(spacing: 16) {
                            Image("DriverIcon")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 80, height: 80)
                                .clipShape(Circle())
                            Text("Drive")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .foregroundColor(.appCreamyWhite)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(20)
                        .background(Color.appPrimaryAccent)
                        .cornerRadius(16)
                    }
                    .buttonStyle(.plain)
                    
                    // Approach
                    Button(action: {
                        onShotTypeSelected(ShotDefaults(type: ShotType.approach, defaultClubName: findLastApproachClub()?.name, defaultLie: 1, defaultDistance: nil))
                    }) {
                        VStack(spacing: 16) {
                            Image("ApproachIcon")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 80, height: 80)
                                .clipShape(Circle())
                            Text("Approach")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .foregroundColor(.appCreamyWhite)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(20)
                        .background(Color.appSkyBlue)
                        .cornerRadius(16)
                    }
                    .buttonStyle(.plain)
                    
                    // Wedge
                    Button(action: {
                        onShotTypeSelected(ShotDefaults(type: ShotType.wedge, defaultClubName: findLastWedge()?.name, defaultLie: 1, defaultDistance: nil))
                    }) {
                        VStack(spacing: 16) {
                            Image("WedgeIcon")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 80, height: 80)
                                .clipShape(Circle())
                            Text("Wedge")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .foregroundColor(.appCreamyWhite)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(20)
                        .background(Color.appNewBlue)
                        .cornerRadius(16)
                    }
                    .buttonStyle(.plain)
                    
                    // Chip
                    Button(action: {
                        onShotTypeSelected(ShotDefaults(type: ShotType.chip, defaultClubName: nil, defaultLie: nil, defaultDistance: nil))
                    }) {
                        VStack(spacing: 16) {
                            Image("ChipIcon")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 80, height: 80)
                                .clipShape(Circle())
                            Text("Chip")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .foregroundColor(.appCreamyWhite)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(20)
                        .background(Color.appRichAccent)
                        .cornerRadius(16)
                    }
                    .buttonStyle(.plain)
                    
                    // Putt
                    Button(action: {
                        onShotTypeSelected(ShotDefaults(type: ShotType.putt, defaultClubName: "Putter", defaultLie: 5, defaultDistance: nil))
                    }) {
                        VStack(spacing: 16) {
                            Image("PutterIcon")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 80, height: 80)
                                .clipShape(Circle())
                            Text("Putt")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .foregroundColor(.appSoftBlack)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(20)
                        .background(Color.appSecondaryAccent)
                        .cornerRadius(16)
                    }
                    .buttonStyle(.plain)
                }
                
                Spacer()
            }
            .padding()
            .background(Color.appCreamyWhite)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func findClub(named name: String) -> Club? {
        let request: NSFetchRequest<Club> = Club.fetchRequest()
        request.predicate = NSPredicate(format: "name == %@", name)
        request.fetchLimit = 1
        do {
            return try context.fetch(request).first
        } catch {
            print("Error fetching club: \(error)")
            return nil
        }
    }

    private func findLastApproachClub() -> Club? {
        let request: NSFetchRequest<Shot> = Shot.fetchRequest()
        let predicate = NSPredicate(format: "club != nil AND club.name != %@ AND club.name != %@", "Driver", "Putter")
        request.predicate = predicate
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Shot.created_on, ascending: false)]
        request.fetchLimit = 1
        do {
            return try context.fetch(request).first?.club
        } catch {
            print("Error fetching last approach club: \(error)")
            return nil
        }
    }
    
    private func findLastWedge() -> Club? {
        let request: NSFetchRequest<Shot> = Shot.fetchRequest()
        let wedgePredicate = NSPredicate(format: "club.name CONTAINS[c] 'Wedge'")
        request.predicate = wedgePredicate
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Shot.created_on, ascending: false)]
        request.fetchLimit = 1
        do {
            return try context.fetch(request).first?.club
        } catch {
            print("Error fetching last wedge: \(error)")
            return nil
        }
    }
}

// A view modifier for consistent button styling
struct ShotTypeButton: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.title)
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.accentColor)
            .foregroundColor(.white)
            .cornerRadius(10)
    }
}

fileprivate struct PreviewHelper {
    static var previewGame: Game {
        let context = PersistenceController.preview.container.viewContext
        let game = Game(context: context)
        game.category = "Preview Round"
        return game
    }
}

#Preview {
    ShotTypeSelectionView(
        onShotTypeSelected: { _ in },
        context: PersistenceController.preview.container.viewContext
    )
} 
 