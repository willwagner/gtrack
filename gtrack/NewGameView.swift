import SwiftUI
import CoreData

struct NewGameView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var navigationManager: NavigationManager
    
    @State private var selectedCategory: String = GameCategory.casual
    
    let columns = [
        GridItem(.flexible()),
        GridItem(.flexible())
    ]
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading) {
                    Text("Select Round Type")
                        .font(.title)
                        .fontWeight(.bold)
                        .padding()
                    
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
            .background(Color.appCreamyWhite)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Create", action: createGame)
                        .buttonStyle(.borderedProminent)
                        .tint(.appRichAccent)
                }
            }
        }
    }
    
    private func createGame() {
        let newGame = Game(context: viewContext)
        newGame.created_on = Date()
        newGame.category = selectedCategory
        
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

