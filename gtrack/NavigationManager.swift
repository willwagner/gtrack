import SwiftUI
import CoreData

/**
 Manages navigation within the application, particularly for programmatic navigation
 after creating a new game and coordinating with NavigationStack.
 */
class NavigationManager: ObservableObject {
    /// Holds a reference to a Game object that should be navigated to after its creation.
    /// This is used to programmatically push the new game's detail view onto the navigation stack.
    @Published var gameToNavigateAfterCreation: Game? = nil
    /// The navigation path for the primary NavigationStack, used to control the stack's content programmatically.
    @Published var navigationPath = NavigationPath()
} 