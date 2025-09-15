//
//  HomeView.swift
//  gtrack
//
//  Created by Will Wagner on 7/9/25.
//

import SwiftUI
import CoreData
import Charts

struct HomeView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @StateObject private var navigationManager = NavigationManager()
    @Binding var selectedTab: Tab
    
    @State private var showingNewGameSheet = false
    @State private var wasShotSaved = false
    
    // Fetch request for saved charts
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \SavedChart.created_on, ascending: false)],
        animation: .default)
    private var savedCharts: FetchedResults<SavedChart>
    
    var body: some View {
        NavigationStack(path: $navigationManager.navigationPath) {
            ScrollView {
                VStack(spacing: 24) {
                    viewInsightsButton
                    startNewSessionButton
                    savedChartsSection
                }
                .padding(.vertical)
            }
            .background(Color.appCreamyWhite)
            .navigationTitle("Quantified Golf")
            .navigationBarTitleDisplayMode(.large)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(Color.appRichAccent, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .navigationDestination(for: NSManagedObjectID.self) { gameID in
                if let game = viewContext.object(with: gameID) as? Game {
                    RoundDetailView(game: game)
                } else {
                    Text("Error: Game not found.")
                }
            }
        }
        .sheet(isPresented: $showingNewGameSheet) {
            NewGameView()
                .environment(\.managedObjectContext, viewContext)
                .environmentObject(navigationManager)
                .onDisappear {
                    if let game = navigationManager.gameToNavigateAfterCreation {
                        // Using a small delay to allow the sheet to dismiss fully before navigating.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            navigationManager.navigationPath.append(game.objectID)
                            navigationManager.gameToNavigateAfterCreation = nil
                        }
                    }
                }
        }
    }
    
    // MARK: - Child Views
    
    private var viewInsightsButton: some View {
        NavigationLink(destination: ProgressReportView()) {
            HStack(spacing: 16) {
                Image("LaunchImage")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 60, height: 60)
                    .clipShape(Circle())
                    .background(Color.white)
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("View Progress")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.appCreamyWhite)
                    Text("See how your game is trending")
                        .font(.subheadline)
                        .foregroundColor(.appCreamyWhite.opacity(0.8))
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.title2)
                    .foregroundColor(.appCreamyWhite)
            }
            .padding(20)
            .background(Color.appSkyBlue)
            .cornerRadius(16)
        }
        .buttonStyle(.plain)
        .padding(.horizontal)
    }
    
    private var startNewSessionButton: some View {
        Button(action: {
            showingNewGameSheet = true
        }) {
            HStack(spacing: 16) {
                Image("CasualIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 60, height: 60)
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Start New Session")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.appCreamyWhite)
                    Text("Record your golf shots")
                        .font(.subheadline)
                        .foregroundColor(.appCreamyWhite.opacity(0.8))
                }
                
                Spacer()
                
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundColor(.appCreamyWhite)
            }
            .padding(20)
            .background(Color.appPrimaryAccent)
            .cornerRadius(16)
        }
        .buttonStyle(.plain)
        .padding(.horizontal)
    }
    
    private var savedChartsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Saved Charts")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.appSoftBlack)
                Spacer()
                NavigationLink("View All", destination: InsightsView(useNavigationView: false))
                    .font(.subheadline)
                    .foregroundColor(.appPrimaryAccent)
            }
            .padding(.horizontal)
            
            if savedCharts.isEmpty {
                ContentUnavailableView("No Saved Charts", systemImage: "chart.bar.xaxis", description: Text("Your saved charts will appear here for quick access."))
                    .foregroundColor(.appRichAccent)
            } else {
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 16) {
                    ForEach(savedCharts) { chart in
                        NavigationLink(destination: chartView(for: chart)) {
                            VStack(spacing: 12) {
                                // Icon based on chart type
                                chartIcon(for: chart)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 70, height: 70)
                                    .clipShape(Circle())
                                
                                Text(chart.name ?? "Untitled Chart")
                                    .font(.headline)
                                    .foregroundColor(chartColor(for: chart) == Color.appSecondaryAccent ? .appSoftBlack : .appCreamyWhite)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(chartColor(for: chart))
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.appNeutralStone, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
        }
    }
    
    @ViewBuilder
    private func chartView(for chart: SavedChart) -> some View {
        let allShots = Self.fetchAllShots(context: viewContext)
        let viewModel = ChartViewModel(allShots: allShots, savedChart: chart, context: viewContext)
        ChartView(viewModel: viewModel)
    }
    
    private static func fetchAllShots(context: NSManagedObjectContext) -> [Shot] {
        let request: NSFetchRequest<Shot> = Shot.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Shot.created_on, ascending: false)]
        do {
            return try context.fetch(request)
        } catch {
            print("Error fetching shots: \(error)")
            return []
        }
    }
    
    private func chartIcon(for chart: SavedChart) -> Image {
        let chartType = ChartTypeValue.toChartType(chart.chartType)
        switch chartType {
        case .fullShot:
            return Image("ApproachIcon")
        case .wedge:
            return Image("WedgeIcon")
        case .chipping:
            return Image("ChipIcon")
        case .putting:
            return Image("PutterIcon")
        }
    }
    
    private func chartColor(for chart: SavedChart) -> Color {
        let chartType = ChartTypeValue.toChartType(chart.chartType)
        switch chartType {
        case .fullShot:
            return Color.appPrimaryAccent
        case .wedge:
            return Color.appNewBlue
        case .chipping:
            return Color.appRichAccent
        case .putting:
            return Color.appSecondaryAccent
        }
    }
    
    private func chartTypeName(for chart: SavedChart) -> String {
        let chartType = ChartTypeValue.toChartType(chart.chartType)
        switch chartType {
        case .fullShot:
            return "Full Shot Chart"
        case .wedge:
            return "Wedge Chart"
        case .chipping:
            return "Chipping Chart"
        case .putting:
            return "Putting Chart"
        }
    }

    private func getAppIcon() -> UIImage {
        if let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any],
           let primaryIcon = icons["CFBundlePrimaryIcon"] as? [String: Any],
           let iconFiles = primaryIcon["CFBundleIconFiles"] as? [String],
           let lastIcon = iconFiles.last {
            return UIImage(named: lastIcon) ?? UIImage()
        }
        return UIImage()
    }
}

#Preview {
    HomeView(selectedTab: .constant(.home))
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
        .environmentObject(NavigationManager())
}