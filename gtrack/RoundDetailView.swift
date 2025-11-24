import SwiftUI
import CoreData

fileprivate enum ActiveSheet: Identifiable {
    case shotEditor(EditorContextIdentifier)
    case typeSelection
    case editRound

    var id: String {
        switch self {
        case .shotEditor(let context):
            return "editor-\(context.id)"
        case .typeSelection:
            return "typeSelection"
        case .editRound:
            return "editRound"
        }
    }
}

struct RoundDetailView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @ObservedObject var game: Game

    /// The fetched shots for the current game, sorted by creation date.
    @FetchRequest
    private var shots: FetchedResults<Shot>

    /// State variable to control the presentation of all sheets.
    @State private var activeSheet: ActiveSheet?
    /// A state variable to track the result of the shot editor.
    @State private var shotSaveResult: ShotSaveResult?
    /// A state variable to hold the ID of the most recently saved shot to avoid race conditions.
    @State private var latestShotID: NSManagedObjectID?
    /// State variable to control the saving interstitial.
    @State private var showingSavingInterstitial = false
    
    init(game: Game) {
        self.game = game
        // Configures the FetchRequest to retrieve only shots related to the provided game.
        // Primary sort by hole number (most recent first), secondary sort by creation date (most recent first).
        _shots = FetchRequest(
            sortDescriptors: [
                NSSortDescriptor(keyPath: \Shot.hole, ascending: false),
                NSSortDescriptor(keyPath: \Shot.created_on, ascending: false)
            ],
            predicate: NSPredicate(format: "game == %@", game),
            animation: .default)
    }

    var body: some View {
        VStack(spacing: 0) {
            if shots.isEmpty {
                VStack(spacing: 8) {
                    Text("No Shot Data")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    Text("Click the + button to start adding shots")
                }
                .foregroundColor(.secondary)
                .padding()
            } else {
                shotList
            }
        }
        .navigationTitle(navigationTitleFor(game: game))
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button(action: { activeSheet = .editRound }) {
                    Label("Edit Round", systemImage: "pencil")
                }
                
                Button(action: {
                    if game.category == GameCategory.rangeSession || game.category == GameCategory.puttingGreen || game.category == GameCategory.chippingPractice || game.category == GameCategory.wedgeSession {
                        addNewPracticeShot()
                    } else {
                        activeSheet = .typeSelection
                    }
                }) {
                    Label("Add Shot", systemImage: "plus")
                }
            }
        }
        // Presents the ShotEditorView sheet when `activeSheet` is not nil.
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .shotEditor(let context):
                ShotEditorView(editorContext: context, mainContext: viewContext, saveResult: $shotSaveResult)
                    .onDisappear {
                        handleShotEditorDismiss(context: context)
                    }
            case .typeSelection:
                // Use the explicitly saved latestShotID if available, otherwise fall back to the first in the fetched list.
                let previousShotID = self.latestShotID ?? self.shots.first?.objectID
                let previousShot = previousShotID != nil ? self.viewContext.object(with: previousShotID!) as? Shot : nil
                
                ShotTypeSelectionView(
                    previousShot: previousShot, // Pass the most recent shot
                    onShotTypeSelected: { defaults in
                        self.shotSaveResult = nil // Reset before showing the editor
                        self.activeSheet = .shotEditor(.new(
                            id: UUID(),
                            gameID: game.objectID,
                            defaults: defaults,
                            previousShotID: previousShotID
                        ))
                    }, context: viewContext)
            case .editRound:
                EditRoundView(game: game, isComplete: .constant(false))
            }
        }
    }
    
    private func handleShotEditorDismiss(context: EditorContextIdentifier) {
        guard let result = shotSaveResult else { return }

        switch result {
        case .saved(let savedShotID):
            if case .new = context {
                if game.category == GameCategory.rangeSession || game.category == GameCategory.puttingGreen || game.category == GameCategory.chippingPractice || game.category == GameCategory.wedgeSession {
                    // Practice loop: show saving interstitial then queue up the next shot
                    showSavingInterstitialAndQueuePracticeShot()
                } else {
                    // Regular game loop: save the latest shot ID and re-show the type selector.
                    self.latestShotID = savedShotID
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        self.activeSheet = .typeSelection
                    }
                }
            }
        case .savedAndContinuePutt(let savedShotID):
            // The user missed a gimme. Immediately queue up the next putt.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                let puttDefaults = ShotDefaults(type: ShotType.putt, defaultClubName: nil, defaultLie: nil, defaultDistance: nil)
                self.shotSaveResult = nil
                self.activeSheet = .shotEditor(.new(id: UUID(), gameID: game.objectID, defaults: puttDefaults, previousShotID: savedShotID))
            }
        case .cancelled:
            // Do nothing on cancellation.
            break
        }
    }
    
    private var shotList: some View {
        List {
            ForEach(shots) { shot in
                // Each `Shot` is a button that presents the editor for an existing shot.
                Button(action: {
                    self.activeSheet = .shotEditor(.edit(shotID: shot.objectID))
                }) {
                    ShotRowView(shot: shot)
                }
            }
            .onDelete(perform: deleteShots)
        }
    }
    
    private func navigationTitleFor(game: Game) -> String {
        if let courseName = game.course?.name {
            return courseName
        } else {
            return game.category ?? "Round Details"
        }
    }

    private func showSavingInterstitialAndQueuePracticeShot() {
        showingSavingInterstitial = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            showingSavingInterstitial = false
            addNewPracticeShot()
        }
    }
    
    private func addNewPracticeShot() {
        // For practice shots, we now just define the context for the editor.
        // The shot object itself will be created inside the ShotEditorView's temporary context.
        self.shotSaveResult = nil // Reset before showing the editor
        
        if game.category == GameCategory.puttingGreen {
            let defaults = ShotDefaults(type: ShotType.putt, defaultClubName: "Putter", defaultLie: nil, defaultDistance: nil)
            self.activeSheet = .shotEditor(.new(
                id: UUID(),
                gameID: game.objectID,
                defaults: defaults,
                previousShotID: self.latestShotID ?? self.shots.first?.objectID
            ))
        } else {
            self.activeSheet = .shotEditor(.new(
                id: UUID(),
                gameID: game.objectID,
                defaults: nil,
                previousShotID: self.latestShotID ?? self.shots.first?.objectID
            ))
        }
    }
    
    private func deleteShots(offsets: IndexSet) {
        withAnimation {
            offsets.map { shots[$0] }.forEach(viewContext.delete)

            do {
                try viewContext.save()
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }
}

struct EditRoundView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    
    enum Mode {
        case create, edit
    }
    
    @ObservedObject var game: Game
    var mode: Mode = .edit
    @Binding var isComplete: Bool
    
    @State private var selectedDate: Date
    @State private var selectedCourse: Course?
    @State private var selectedWeather: Int16
    @State private var windSpeed: Int16
    @State private var temperature: Int16
    @State private var showingNewCourseSheet = false
    
    private var selectedWeatherString: Binding<String> {
        Binding<String>(
            get: {
                WeatherOptions.allOptions[Int(self.selectedWeather)]
            },
            set: {
                if let index = WeatherOptions.allOptions.firstIndex(of: $0) {
                    self.selectedWeather = Int16(index)
                }
            }
        )
    }
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Course.name, ascending: true)],
        animation: .default)
    private var courses: FetchedResults<Course>
    
    init(game: Game, mode: Mode = .edit, isComplete: Binding<Bool>) {
        self.game = game
        self.mode = mode
        self._isComplete = isComplete
        
        _selectedDate = State(initialValue: game.created_on ?? Date())
        _selectedCourse = State(initialValue: game.course)
        _selectedWeather = State(initialValue: game.weather)
        _windSpeed = State(initialValue: game.wind_speed)
        _temperature = State(initialValue: game.temperature)
    }
    
    var body: some View {
        Form {
            Section(header: Text("Details").foregroundColor(.appSoftBlack)) {
                DatePicker("Date", selection: $selectedDate)
                
                HStack {
                    Picker("Course", selection: $selectedCourse) {
                        Text("No Course").tag(nil as Course?)
                        ForEach(courses) { course in
                            Text(course.name ?? "Unknown Course").tag(course as Course?)
                        }
                    }
                    
                    Spacer()
                    
                    Button(action: { showingNewCourseSheet = true }) {
                        Image(systemName: "plus.circle.fill")
                    }
                    .buttonStyle(.plain)
                }
                .foregroundColor(.appSoftBlack)
            }
            
            Section(header: Text("Conditions").foregroundColor(.appSoftBlack)) {
                Picker("Weather", selection: selectedWeatherString) {
                    ForEach(WeatherOptions.allOptions, id: \.self) { option in
                        Text(option).tag(option)
                    }
                }
                .foregroundColor(.appSoftBlack)
                
                Stepper("Wind Speed: \(windSpeed) MPH", value: $windSpeed, in: 0...100)
                Stepper("Temperature: \(temperature)°F", value: $temperature, in: 0...120)
            }
        }
        .background(Color.appCreamyWhite)
        .navigationTitle(mode == .create ? "Round Details" : "Edit Round")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel", action: { dismiss() })
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(mode == .create ? "Start Round" : "Save", action: saveChangesAndDismiss)
            }
        }
        .sheet(isPresented: $showingNewCourseSheet) {
            NewCourseView()
        }
    }
    
    private func saveChangesAndDismiss() {
        game.created_on = selectedDate
        game.course = selectedCourse
        game.weather = selectedWeather
        game.wind_speed = windSpeed
        game.temperature = temperature
        
    do {
        try viewContext.save()
            isComplete = true
            dismiss()
    } catch {
            print("Error saving changes: \(error)")
        }
    }
}


// Preview
#if DEBUG
struct RoundDetailView_Previews: PreviewProvider {
    static var previews: some View {
        let viewContext = PersistenceController.preview.container.viewContext
        
        // Create a dummy Game for the preview.
        let newGame = Game(context: viewContext)
        newGame.created_on = Date()
        newGame.category = "Casual"
        newGame.weather = 0

        // Create a dummy Course for the preview.
        let course = Course(context: viewContext)
        course.name = "Pebble Beach"
        newGame.course = course
        
        return NavigationView {
            RoundDetailView(game: newGame)
        .environment(\.managedObjectContext, viewContext)
} 
    }
}
#endif 
