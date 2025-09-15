//
//  ShotEditorView.swift
//  gtrack
//
//  Created by Will Wagner on 7/9/25.
//

import SwiftUI
import CoreData

/**
 A temporary, codable struct to hold the state of a new shot being drafted.
 This allows the app to save and restore input without altering the Core Data schema.
 */
struct DraftShotState: Codable {
    // We store the club's URI because NSManagedObjectID is not directly Codable.
    var clubURI: String?
    
    var type: Int16
    var hole: Int16
    var lie_type: Int16
    
    var target_distance: Int16
    var target_height: Int16
    var target_wind_speed: Int16
    var target_wind_direction: Int16
    
    var result_distance: Int16
    var result_side: Int16
    var strike_updown: Int16
    var strike_side: Int16
    var result_shape: Int16
    
    // Initializer to capture state from a Shot managed object
    init(from shot: Shot) {
        self.clubURI = shot.club?.objectID.uriRepresentation().absoluteString
        self.type = shot.type
        self.hole = shot.hole
        self.lie_type = shot.lie_type
        self.target_distance = shot.target_distance
        self.target_height = shot.target_height
        self.target_wind_speed = shot.target_wind_speed
        self.target_wind_direction = shot.target_wind_direction
        self.result_distance = shot.result_distance
        self.result_side = shot.result_side
        self.strike_updown = shot.strike_updown
        self.strike_side = shot.strike_side
        self.result_shape = shot.result_shape
    }
}


/**
 Defines the different steps (forms) within the shot editing process.
 Conforms to `CaseIterable` for easy iteration and `Identifiable` for use in SwiftUI views.
 */
enum ShotEditorStep: String, CaseIterable, Identifiable {
    case preshot = "Preshot" // Represents the pre-shot details form.
    case result = "Result"     // Represents the shot result details form.

    var id: String { self.rawValue }
}

/**
 A SwiftUI view for adding a new golf shot or editing an existing one.
 It uses a temporary Core Data context for edits to allow for cancellation without affecting the main context.
 */
struct ShotEditorView: View {
    /// The current phase of the scene, used to detect when the app is backgrounded.
    @Environment(\.scenePhase) private var scenePhase
    /// Dismisses the current presentation (sheet).
    @Environment(\.dismiss) var dismiss
    /// The context in which the editor is being presented (new or edit).
    let editorContext: EditorContextIdentifier
    
    /// The main Core Data managed object context.
    let mainContext: NSManagedObjectContext
    
    /// A binding to communicate back to the parent view whether the shot was saved or cancelled.
    @Binding var saveResult: ShotSaveResult?

    /// The Shot object being edited or created. Optional, populated in `onAppear`.
    @State private var shot: Shot?
    /// A temporary Core Data context for managing edits, isolated from the main context.
    private var temporaryContext: NSManagedObjectContext

    /// Controls the currently displayed step in the `TabView` (Preshot or Result).
    @State private var currentStep: ShotEditorStep = .preshot
    /// Keeps track of steps that have been visited (completed) to enable save button.
    @State private var completedSteps: Set<ShotEditorStep> = []
    /// State to control the presentation of the "gimme putt" confirmation dialog.
    @State private var showGimmeAlert = false

    /**
     Initializes the ShotEditorView.
     - Parameters:
        - editorContext: The context for the editor, `.new` or `.edit`.
        - mainContext: The main Core Data context from which the temporary context will be parented.
        - wasSaved: A binding to report back if the shot was saved.
     */
    init(editorContext: EditorContextIdentifier, mainContext: NSManagedObjectContext, saveResult: Binding<ShotSaveResult?>) {
        self.editorContext = editorContext
        self.mainContext = mainContext
        self._saveResult = saveResult

        // Create a new temporary context for isolated edits.
        temporaryContext = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
        temporaryContext.parent = mainContext

        _shot = State(initialValue: nil) // `shot` will be populated in `onAppear`.
    }

    var body: some View {
        VStack { // Main container
            // Conditionally display Preshot or Result form
            if currentStep == .preshot {
                    if let currentShot = shot {
                        PreshotFormView(shot: currentShot, temporaryContext: temporaryContext)
                    } else {
                        // Placeholder while shot object is loading.
                        Text("Loading Preshot details...")
                    }
            } else { // currentStep is .result
                    if let currentShot = shot {
                        ResultFormView(shot: currentShot, temporaryContext: temporaryContext)
                    } else {
                        // Placeholder while shot object is loading.
                        Text("Loading Result details...")
                }
            }
            
            // Bottom navigation buttons
            HStack {
                // "Previous" or "Cancel" button
                Button(action: {
                    if currentStep == .result {
                        currentStep = .preshot
                    } else {
                        cancelAndDismiss()
                    }
                }) {
                    Text(currentStep == .result ? "Previous" : "Cancel")
                        .frame(maxWidth: .infinity)
                }

                // "Next" or "Save" button
                Button(action: {
                    if currentStep == .preshot {
                        // When moving to the result step, default the result distance.
                        if let currentShot = shot {
                            currentShot.result_distance = currentShot.target_distance
                        }
                        currentStep = .result
                    } else {
                        // If on the last step, this is a save and dismiss action
                        saveAndDismiss()
                    }
                }) {
                    Text(currentStep == .preshot ? "Next" : "Save")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .onAppear { // Executes code when the view appears.
            UIApplication.shared.isIdleTimerDisabled = true
            switch editorContext {
            case .new(let gameID, let defaults, let previousShotID):
                initializeNewShot(gameID: gameID, defaults: defaults, previousShotID: previousShotID)
            case .edit(let shotID):
                editExistingShot(with: shotID)
            }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: scenePhase) {
            // When the app moves to the background, save a draft of a *new* shot.
            if scenePhase == .inactive || scenePhase == .background {
                saveDraft()
            }
        }
        .alert("Gimme Putt?", isPresented: $showGimmeAlert) {
            Button("Yes, Made It") { handleGimmeMade() }
            Button("No, Missed Again") { handleGimmeMissed() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You missed by less than 3 feet. Did you make the next putt?")
        }
    }

    private func cancelAndDismiss() {
        // Discard any unsaved changes in the temporary context.
        temporaryContext.rollback()
        // Clear any saved draft state.
        clearDraft()
        saveResult = .cancelled
        dismiss()
    }

    /// Initializes a new shot object in the temporary context.
    private func initializeNewShot(gameID: NSManagedObjectID, defaults: ShotDefaults?, previousShotID: NSManagedObjectID?) {
            temporaryContext.perform {
                // Check if a shot has already been initialized for this context to prevent re-running.
                guard self.shot == nil else { return }

                let newShot = Shot(context: temporaryContext)
                
            guard let gameInTemporaryContext = self.temporaryContext.object(with: gameID) as? Game else {
                fatalError("Failed to retrieve Game object in temporary context with ID: \(gameID)")
                    }

            // Apply a saved draft if one exists, otherwise apply defaults from the manager.
            if let draft = loadDraft() {
                applyDraft(draft, to: newShot)
                clearDraft()
            } else {
                ShotDefaultsManager.shared.applyDefaults(
                    for: newShot,
                    in: gameInTemporaryContext,
                    with: defaults,
                    previousShotID: previousShotID,
                    from: temporaryContext
                )
            }

                    DispatchQueue.main.async {
                        self.shot = newShot
                    }
        }
    }
    
    private func editExistingShot(with shotID: NSManagedObjectID) {
        temporaryContext.perform {
                    // Fetch the existing Shot object into the temporary context for editing.
            let fetchedShot = temporaryContext.object(with: shotID) as? Shot
                    
                    // Ensure the related game object is also faulted into the temporary context.
                    _ = fetchedShot?.game // Access to fault the game into the temporary context.

                    // Assign the fetched shot to the `@State` variable on the main thread.
                    DispatchQueue.main.async {
                        self.shot = fetchedShot
                    }
                }
    }

    // MARK: - Draft Management
    
    /// Saves the current state of a *new* shot to UserDefaults.
    private func saveDraft() {
        // Only save a draft if we're in the process of creating a new shot.
        guard case .new = editorContext, let shot = shot else { return }

        let draft = DraftShotState(from: shot)
        if let encoded = try? JSONEncoder().encode(draft) {
            UserDefaults.standard.set(encoded, forKey: "shotDraftState")
        }
    }
    
    /// Loads a `DraftShotState` from UserDefaults.
    private func loadDraft() -> DraftShotState? {
        guard let data = UserDefaults.standard.data(forKey: "shotDraftState"),
              let decoded = try? JSONDecoder().decode(DraftShotState.self, from: data) else {
            return nil
        }
        return decoded
    }
    
    /// Applies a loaded draft's values to a new Shot object.
    private func applyDraft(_ draft: DraftShotState, to newShot: Shot) {
        newShot.type = draft.type
        newShot.hole = draft.hole
        newShot.lie_type = draft.lie_type
        newShot.target_distance = draft.target_distance
        newShot.target_height = draft.target_height
        newShot.target_wind_speed = draft.target_wind_speed
        newShot.target_wind_direction = draft.target_wind_direction
        newShot.result_distance = draft.result_distance
        newShot.result_side = draft.result_side
        newShot.strike_updown = draft.strike_updown
        newShot.strike_side = draft.strike_side
        newShot.result_shape = draft.result_shape

        // Restore the club using its saved URI.
        if let clubURIString = draft.clubURI,
           let clubURI = URL(string: clubURIString),
           let clubID = temporaryContext.persistentStoreCoordinator?.managedObjectID(forURIRepresentation: clubURI),
           let club = temporaryContext.object(with: clubID) as? Club {
            newShot.club = club
        }
    }
    
    /// Clears any saved draft from UserDefaults.
    private func clearDraft() {
        UserDefaults.standard.removeObject(forKey: "shotDraftState")
    }

    /// Computed property to determine if the save button should be enabled.
    /// Currently, it requires both Preshot and Result steps to have been visited.
    private var canSave: Bool {
        completedSteps.contains(.preshot) && completedSteps.contains(.result)
    }

    /// Saves the changes made in the temporary context to its parent (main) context and then to the persistent store.
    private func saveShot() {
        temporaryContext.performAndWait {
            do {
                // First, save the temporary context. This pushes changes to the parent (main) context.
                try self.temporaryContext.save()
                
                // Second, save the main context to persist the changes to disk.
                // This is done synchronously to guarantee data is saved before dismissal.
                self.mainContext.performAndWait {
                    do {
                        try self.mainContext.save()
                    } catch {
                        let nsError = error as NSError
                        // In a real app, you would handle this error more gracefully.
                        print("Error saving main context: \(nsError), \(nsError.userInfo)")
                    }
                }
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error saving temporary context: \(nsError), \(nsError.userInfo)")
            }
        }
    }

    /// Saves the current shot and then dismisses the view.
    private func saveAndDismiss() {
        guard let shotToSave = self.shot else { return }

        // Check for the "gimme" putt scenario
        let isMissedPutt = shotToSave.type == ShotType.putt && shotToSave.result_distance > 0
        let isGimmeRange = shotToSave.result_distance < 36 // 36 inches = 3 feet

        if isMissedPutt && isGimmeRange {
            showGimmeAlert = true
        } else {
            // Standard save flow
            ShotDefaultsManager.shared.updateLastUsedValues(from: shotToSave)
            saveShot()
            clearDraft()
            saveResult = .saved(savedShotID: shotToSave.objectID)
            dismiss()
        }
    }

    private func handleGimmeMade() {
        guard let missedPutt = self.shot else { return }

        // 1. Save the initial missed putt
        ShotDefaultsManager.shared.updateLastUsedValues(from: missedPutt)
        saveShot()

        // 2. Create and save the second "made" putt
        let madePutt = Shot(context: temporaryContext)
        madePutt.game = missedPutt.game
        madePutt.created_on = Date()
        madePutt.hole = missedPutt.hole
        madePutt.club = missedPutt.club
        madePutt.type = ShotType.putt
        madePutt.target_distance = missedPutt.result_distance // The gimme is from the missed distance
        madePutt.result_distance = 0 // Made it
        madePutt.result_side = 0
        madePutt.result_updown = 0
        
        // Inherit and potentially reverse break/slope
        if missedPutt.result_updown > 0 { // Missed long
            madePutt.putt_break = -missedPutt.putt_break
            madePutt.putt_slope = -missedPutt.putt_slope
        } else { // Missed short
            madePutt.putt_break = missedPutt.putt_break
            madePutt.putt_slope = missedPutt.putt_slope
        }
        
        ShotDefaultsManager.shared.updateLastUsedValues(from: madePutt) // This will increment the hole
        saveShot() // This saves the temporary context which now contains both shots

        clearDraft()
        saveResult = .saved(savedShotID: madePutt.objectID)
        dismiss()
    }

    private func handleGimmeMissed() {
        guard let missedPutt = self.shot else { return }
        ShotDefaultsManager.shared.updateLastUsedValues(from: missedPutt)
        saveShot()
        clearDraft()
        saveResult = .savedAndContinuePutt(savedShotID: missedPutt.objectID)
        dismiss()
    }

    private func findClub(named name: String) -> Club? {
        let request: NSFetchRequest<Club> = Club.fetchRequest()
        request.predicate = NSPredicate(format: "name == %@", name)
        request.fetchLimit = 1
        do {
            return try temporaryContext.fetch(request).first
        } catch {
            print("Error fetching club: \(error)")
            return nil
        }
    }
}

/// Formatter for displaying date and time (not currently used directly in view, but useful for context).
private let itemFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateStyle = .short
    formatter.timeStyle = .medium
    return formatter
}()

/// Preview provider for ShotEditorView.
#Preview {
    let result = PersistenceController(inMemory: true)
    let viewContext = result.container.viewContext

    // Setup a dummy Game for preview purposes.
    let game = Game(context: viewContext)
    game.created_on = Date()

    // To preview editing, create a shot first.
    let shot = Shot(context: viewContext)
    shot.created_on = Date()
    shot.game = game

    // Provide previews for both new shot and edit shot scenarios.
    return Group {
        ShotEditorView(
            editorContext: .new(gameID: game.objectID, defaults: nil, previousShotID: nil),
            mainContext: viewContext,
            saveResult: .constant(nil)
        )
        
        ShotEditorView(
            editorContext: .edit(shotID: shot.objectID),
            mainContext: viewContext,
            saveResult: .constant(nil)
        )
    }
}
