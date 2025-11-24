import CoreData

/**
 A singleton class responsible for managing the Core Data stack of the application.
 It provides methods for setting up the persistent container and accessing the managed object context.
 */
class PersistenceController: ObservableObject {
    /// The shared singleton instance of the persistence controller.
    static let shared = PersistenceController()

    /// Predefined list of golf clubs to be loaded as default data if no clubs exist.
    static let defaultClubs: [(name: String, type: Int16, order: Int16)] = [
        ("Driver", ClubType.driver, 0),
        ("3 Wood", ClubType.wood, 1),
        ("4 Wood", ClubType.wood, 2),
        ("5 Wood", ClubType.wood, 3),
        ("7 Wood", ClubType.wood, 4),
        ("2 Iron", ClubType.iron, 5),
        ("3 Iron", ClubType.iron, 6),
        ("4 Iron", ClubType.iron, 7),
        ("5 Iron", ClubType.iron, 8),
        ("6 Iron", ClubType.iron, 9),
        ("7 Iron", ClubType.iron, 10),
        ("8 Iron", ClubType.iron, 11),
        ("9 Iron", ClubType.iron, 12),
        ("Pitching Wedge", ClubType.wedge, 13),
        ("Gap Wedge", ClubType.wedge, 14),
        ("Sand Wedge", ClubType.wedge, 15),
        ("Lob Wedge", ClubType.wedge, 16),
        ("Putter", ClubType.putter, 17)
    ]

    static let defaultClubsToOwn: Set<String> = [
        "Driver", "3 Wood", "5 Wood",
        "4 Iron", "5 Iron", "6 Iron", "7 Iron", "8 Iron", "9 Iron",
        "Pitching Wedge", "Gap Wedge", "Sand Wedge", "Lob Wedge", "Putter"
    ]

    /// A published property (though likely unused directly in SwiftUI views, kept for potential future use).
    /// This property was previously used for navigation related to game creation.
    @Published var gameToNavigateAfterCreation: Game? // Marked for potential removal if not used elsewhere.

    /// A static instance of `PersistenceController` configured for in-memory storage,
    /// suitable for SwiftUI previews and testing environments.
    static var preview: PersistenceController = {
        let result = PersistenceController(inMemory: true)
        let viewContext = result.container.viewContext
        // Add sample data for preview here if needed
        do {
            try viewContext.save()
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)") // Reports save errors.
        }
        return result
    }()

    /// The Core Data persistent container, which manages the Core Data stack.
    let container: NSPersistentContainer

    /**
     Initializes a new `PersistenceController` instance.
     - Parameter inMemory: If true, the persistent store will be in-memory (for testing/previews); otherwise, it's persistent.
     */
    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "gtrack")

        guard let description = container.persistentStoreDescriptions.first else {
            fatalError("Failed to retrieve a persistent store description.")
        }
        description.setOption(true as NSNumber, forKey: NSMigratePersistentStoresAutomaticallyOption)
        description.setOption(true as NSNumber, forKey: NSInferMappingModelAutomaticallyOption)
        
        if inMemory {
            // Configures the persistent store to be in-memory (disposable) for testing or previews.
            description.url = URL(fileURLWithPath: "/dev/null")
        }
        
        // Loads the persistent stores asynchronously.
        container.loadPersistentStores(completionHandler: { (storeDescription, error) in
            if let error = error as NSError? {
                fatalError("Unresolved error \(error), \(error.userInfo)") // Reports loading errors.
            }

            let viewContext = self.container.viewContext
            
            // Load default clubs if none exist
            self.loadDefaultClubs(context: viewContext)
            
            // Migrate old data
            self.migrateClubTypes(context: viewContext)
            self.migrateShotResultDistances(context: viewContext)
            self.migrateErrantMishits(context: viewContext)
        })
        // Ensures that changes from parent contexts (like background contexts) are automatically merged.
        self.container.viewContext.automaticallyMergesChangesFromParent = true
    }
    
    /**
     Saves the main view context if there are any changes.
     */
    func save() {
        let context = container.viewContext
        if context.hasChanges {
            do {
                try context.save()
            } catch {
                // In a real application, you would handle this error appropriately.
                // For now, we'll just log it.
                let nsError = error as NSError
                print("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }
    
    /// Loads default golf club data into Core Data if no clubs are currently present.
    /// - Parameter context: The managed object context to perform the fetch and save operations on.
    private func loadDefaultClubs(context: NSManagedObjectContext) {
        let fetchRequest: NSFetchRequest<Club> = Club.fetchRequest() // Changed to GolfClub
        do {
            let count = try context.count(for: fetchRequest)
            if count == 0 { // Only load default clubs if no clubs exist
                for (index, clubData) in PersistenceController.defaultClubs.enumerated() {
                    let newClub = Club(context: context) // Changed to GolfClub
                    newClub.id = UUID() // Assign a new UUID
                    newClub.name = clubData.name
                    newClub.club_type = clubData.type
                    newClub.is_custom = false // Mark as not custom
                    newClub.order = Int16(index) // Assign order based on array index
                    newClub.is_owned = PersistenceController.defaultClubsToOwn.contains(clubData.name)
                }
                try context.save()
                print("Default clubs loaded successfully.")
            }
        } catch {
            let nsError = error as NSError
            print("Could not load default clubs: \(nsError), \(nsError.userInfo)")
        }
    }

    private func migrateClubTypes(context: NSManagedObjectContext) {
        let fetchRequest: NSFetchRequest<Club> = Club.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "is_custom == false")

        do {
            let clubs = try context.fetch(fetchRequest)
            var hasChanges = false
            for club in clubs {
                if club.club_type == 0 { // Assuming 0 is the default/unset value
                    if let name = club.name {
                        if name.contains("Driver") {
                            club.club_type = ClubType.driver
                        } else if name.contains("Wood") {
                            club.club_type = ClubType.wood
                        } else if name.contains("Iron") {
                            club.club_type = ClubType.iron
                        } else if name.contains("Wedge") {
                            club.club_type = ClubType.wedge
                        } else if name.contains("Putter") {
                            club.club_type = ClubType.putter
                        }
                        hasChanges = true
                    }
                }
            }
            if hasChanges {
                try context.save()
                print("Club types migrated successfully.")
            }
        } catch {
            let nsError = error as NSError
            print("Could not migrate club types: \(nsError), \(nsError.userInfo)")
        }
    }

    private func migrateShotResultDistances(context: NSManagedObjectContext) {
        let fetchRequest: NSFetchRequest<Shot> = Shot.fetchRequest()
        let puttOrChipPredicate = NSPredicate(format: "type == %d OR type == %d", ShotType.putt, ShotType.chip)
        fetchRequest.predicate = puttOrChipPredicate
        
        do {
            let shots = try context.fetch(fetchRequest)
            if shots.isEmpty { return }

            var hasChanges = false
            for shot in shots {
                let newDistance = Int16(round(sqrt(pow(Double(shot.result_updown), 2) + pow(Double(shot.result_side), 2))))
                if shot.result_distance != newDistance {
                    shot.result_distance = newDistance
                    hasChanges = true
                }
            }
            
            if hasChanges {
                try context.save()
                print("Successfully migrated shot result distances.")
            }
        } catch {
            let nsError = error as NSError
            print("Could not migrate shot result distances: \(nsError), \(nsError.userInfo)")
        }
    }

    private func migrateErrantMishits(context: NSManagedObjectContext) {
        let fetchRequest: NSFetchRequest<Shot> = Shot.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "outcome == 0 AND result_distance > 0")
        
        do {
            let shotsToFix = try context.fetch(fetchRequest)
            if shotsToFix.isEmpty { return }
            
            for shot in shotsToFix {
                shot.outcome = 1 // Change from "Mis-hit" to "Hit well"
            }
            
            try context.save()
            print("Successfully migrated \(shotsToFix.count) errantly marked mis-hit shots.")
        } catch {
            let nsError = error as NSError
            print("Could not migrate errant mis-hit shots: \(nsError), \(nsError.userInfo)")
        }
    }
} 
