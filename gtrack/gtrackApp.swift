//
//  gtrackApp.swift
//  gtrack
//
//  Created by Will Wagner on 7/9/25.
//

import SwiftUI

// MARK: - Tab Enum
enum Tab {
    case home, insights, data, settings
}

// MARK: - Color Palette Extension
extension Color {
    // Earthy & Refined Palette
    static let appPrimaryAccent = Color(red: 0/255, green: 130/255, blue: 116/255) // #008274
    static let appSecondaryAccent = Color(red: 238/255, green: 232/255, blue: 169/255) // #eee8a9
    static let appSkyBlue = Color(red: 105/255, green: 161/255, blue: 186/255) // #69A1BA
    static let appNeutralStone = Color(red: 181/255, green: 185/255, blue: 176/255) // #B5B9B0
    static let appRichAccent = Color(red: 63/255, green: 92/255, blue: 90/255) // #3F5C5A
    static let appCreamyWhite = Color(red: 248/255, green: 248/255, blue: 245/255) // #F8F8F5
    static let appSoftBlack = Color(red: 51/255, green: 51/255, blue: 51/255) // #333333
    static let appNewBlue = Color(red: 74/255, green: 124/255, blue: 159/255) // #4A7C9F
}

/**
 The main entry point of the gtrack application.
 It sets up the Core Data environment and the primary tab-based navigation structure.
 */
@main
struct gtrackApp: App {
    let persistenceController = PersistenceController.shared
    @StateObject private var navigationManager = NavigationManager()
    @State private var selectedTab: Tab = .home
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding: Bool = false

    var body: some Scene {
        WindowGroup {
            if hasCompletedOnboarding {
                TabView(selection: $selectedTab) {
                    HomeView(selectedTab: $selectedTab)
                        .tabItem {
                            Label("Home", systemImage: "house.fill")
                        }
                        .tag(Tab.home)
                    
                    InsightsView()
                        .tabItem {
                            Label("Insights", systemImage: "lightbulb.fill")
                        }
                        .tag(Tab.insights)
                    
                    DataView()
                        .tabItem {
                            Label("Data", systemImage: "doc.fill")
                        }
                        .tag(Tab.data)
                    
                    SettingsView()
                        .tabItem {
                            Label("Settings", systemImage: "gearshape.fill")
                        }
                        .tag(Tab.settings)
                }
                .accentColor(.appRichAccent)
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
                .environmentObject(navigationManager)
            } else {
                OnboardingView {
                    hasCompletedOnboarding = true
                }
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
            }
        }
    }
}
