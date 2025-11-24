import SwiftUI
import CoreData
import Combine

struct NewGameView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var navigationManager: NavigationManager
    
    // Enum to manage the steps of game creation
    private enum CreationStep {
        case selectType, enterDetails
    }
    
    @State private var currentStep: CreationStep = .selectType
    
    // State for Step 1: Type Selection
    @State private var selectedCategory: String = GameCategory.casual
    
    // State for Step 2: Details
    @State private var selectedDate: Date = Date()
    @State private var selectedCourse: Course?
    @State private var selectedWeather: Int16 = 0
    @State private var windSpeed: Int16 = 0
    @State private var temperature: Int16 = 70
    @State private var showingNewCourseSheet = false
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Course.name, ascending: true)],
        animation: .default)
    private var courses: FetchedResults<Course>
    
    private var selectedWeatherString: Binding<String> {
        Binding<String>(
            get: { WeatherOptions.allOptions[Int(self.selectedWeather)] },
            set: {
                if let index = WeatherOptions.allOptions.firstIndex(of: $0) {
                    self.selectedWeather = Int16(index)
                }
            }
        )
    }

    let columns = [
        GridItem(.flexible()),
        GridItem(.flexible())
    ]
    
    var body: some View {
        NavigationView {
            VStack {
                switch currentStep {
                case .selectType:
                    typeSelectionStep
                case .enterDetails:
                    detailsStep
                }
            }
            .background(Color.appCreamyWhite)
            .navigationTitle(currentStep == .selectType ? "Select Round Type" : "Round Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(currentStep == .selectType ? "Cancel" : "Back") {
                        if currentStep == .selectType {
                            dismiss()
                        } else {
                            currentStep = .selectType
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if currentStep == .selectType {
                        Button("Next") {
                            currentStep = .enterDetails
                        }
                    } else {
                        Button("Start Round", action: createGameAndDismiss)
                    }
                }
            }
        }
    }
    
    // MARK: - View Builders for Steps
    
    private var typeSelectionStep: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 20) {
                ForEach(GameCategory.allCategories, id: \.self) { category in
                    Button(action: {
                        self.selectedCategory = category
                    }) {
                        VStack {
                            Image(categoryIconName(for: category))
                                .resizable()
                                .scaledToFit()
                                .frame(width: 80, height: 80)
                            Text(category)
                                .fontWeight(.semibold)
                        }
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(selectedCategory == category ? Color.appPrimaryAccent.opacity(0.3) : Color.clear)
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(selectedCategory == category ? Color.appPrimaryAccent : Color.gray.opacity(0.5), lineWidth: 2)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
        }
    }
    
    private var detailsStep: some View {
        Form {
            Section(header: Text("Details")) {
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
            }
            
            Section(header: Text("Conditions")) {
                Picker("Weather", selection: selectedWeatherString) {
                    ForEach(WeatherOptions.allOptions, id: \.self) { option in
                        Text(option).tag(option)
                    }
                }
                Stepper("Wind Speed: \(windSpeed) MPH", value: $windSpeed, in: 0...100)
                Stepper("Temperature: \(temperature)°F", value: $temperature, in: 0...120)
            }
        }
        .sheet(isPresented: $showingNewCourseSheet) {
            NewCourseView()
        }
    }
    
    // MARK: - Functions
    
    private func createGameAndDismiss() {
        let newGame = Game(context: viewContext)
        newGame.category = selectedCategory
        newGame.created_on = selectedDate
        newGame.course = selectedCourse
        newGame.weather = selectedWeather
        newGame.wind_speed = windSpeed
        newGame.temperature = temperature
        
        do {
            try viewContext.save()
            navigationManager.gameToNavigateAfterCreation = newGame
            dismiss()
        } catch {
            print("Error saving game: \(error)")
        }
    }
    
    private func categoryIconName(for category: String) -> String {
        switch category {
        case GameCategory.casual:
            return "CasualIcon"
        case GameCategory.tournament:
            return "TournamentIcon"
        case GameCategory.rangeSession:
            return "RangeIcon"
        case GameCategory.puttingGreen:
            return "PuttingSessionIcon"
        case GameCategory.chippingPractice:
            return "ChippingSessionIcon"
        case GameCategory.wedgeSession:
            return "WedgeSessionIcon"
        default:
            return "CasualIcon"
        }
    }
}

/// Preview provider for NewGameView.
#Preview {
    NewGameView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
        .environmentObject(NavigationManager()) // Provides a dummy NavigationManager for preview.
} 

