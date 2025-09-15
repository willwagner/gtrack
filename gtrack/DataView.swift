//
//  DataView.swift
//  gtrack
//
//  Created by Will Wagner on 7/9/25.
//

import SwiftUI
import CoreData

/**
 A view that displays a list of golf games (rounds) stored in Core Data.
 It allows users to add new games, view details of existing games, and delete games.
 */
struct DataView: View {
    /// The Core Data managed object context from the environment.
    @Environment(\.managedObjectContext) private var viewContext
    /// The navigation manager to handle programmatic navigation.
    @EnvironmentObject var navigationManager: NavigationManager

    /// Fetches all Game objects from Core Data, sorted by creation date.
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Game.created_on, ascending: false)],
        animation: .default)
    private var games: FetchedResults<Game>

    /// State variable to control the presentation of the NewGameView sheet.
    @State private var showingNewGameSheet = false
    @State private var wasShotSaved = false
    @State private var viewID = UUID()

    private let dataDeletedPublisher = NotificationCenter.default.publisher(for: NotificationNames.dataDeleted)

    var body: some View {
        // NavigationStack manages the navigation path for pushing and popping views.
        NavigationStack(path: $navigationManager.navigationPath) {
            VStack { // Explicitly wrap List and Text in a VStack for layout control.
                List {
                    // Iterate over fetched games to display each in a row.
                    ForEach(games) { game in
                        // NavigationLink pushes RoundDetailView onto the navigation stack when a game is selected.
                        NavigationLink(value: game.objectID) {
                            GameRowView(game: game) // Custom view for displaying game details in a row.
                        }
                    }
                    .onDelete(perform: deleteGames) // Enables swipe-to-delete functionality.
                }
                .id(viewID)
            }
            .navigationTitle("My Golf Data") // Sets the title for the navigation bar.
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(Color.appPrimaryAccent, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar { // Configures toolbar items for the navigation bar.
                ToolbarItem(placement: .navigationBarTrailing) {
                    EditButton() // Provides a system-standard edit button for the list.
                }
                ToolbarItem {
                    Button(action: {
                        showingNewGameSheet = true // Presents the NewGameView sheet.
                    }) {
                        Label("Add Round", systemImage: "plus") // Button to add a new round.
                    }
                }
            }
            // Defines the destination view when an NSManagedObjectID is pushed onto the navigation path.
            .navigationDestination(for: NSManagedObjectID.self) { gameID in
                // Fetches the Game object using its ID from the current viewContext.
                if let game = viewContext.object(with: gameID) as? Game {
                    RoundDetailView(game: game)
                } else {
                    Text("Error: Game not found.") // Error message if game object cannot be fetched.
                }
            }
        }
        // Presents NewGameView as a sheet.
        .sheet(isPresented: $showingNewGameSheet) {
            NewGameView()
                .environment(\.managedObjectContext, viewContext)
                .environmentObject(navigationManager)
                .onDisappear {
                    // Logic to trigger navigation to the newly created game after the sheet dismisses.
                    if let game = navigationManager.gameToNavigateAfterCreation {
                        // Pushes the gameID onto the NavigationStack path after a short delay
                        // to ensure the sheet has fully dismissed, preventing navigation issues.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            navigationManager.navigationPath.append(game.objectID)
                            navigationManager.gameToNavigateAfterCreation = nil // Clears the game after navigation.
                        }
                    }
                }
        }
        .onReceive(dataDeletedPublisher) { _ in
            navigationManager.navigationPath = NavigationPath()
            self.viewID = UUID()
        }
    }

    /// Deletes selected games from the list and Core Data.
    private func deleteGames(offsets: IndexSet) {
        withAnimation {
            offsets.map { games[$0] }.forEach(viewContext.delete)

            do {
                try viewContext.save()
            } catch {
                // Catches and reports Core Data save errors.
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }
}

/// Formatter for displaying date and time of items.
private let itemFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateFormat = "MMM d, yyyy HH:mm:ss" // Explicit date and time format.
    return formatter
}()

/// Preview provider for DataView.
#Preview {
    DataView().environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
} 
