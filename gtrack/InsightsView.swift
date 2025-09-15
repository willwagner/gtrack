//
//  InsightsView.swift
//  gtrack
//
//  Created by Will Wagner on 7/9/25.
//

import SwiftUI
import CoreData

/**
 A view that provides access to standard and custom reports.
 It displays a list of available reports and allows for the creation and deletion of custom reports.
 */
struct InsightsView: View {
    @Environment(\.managedObjectContext) private var viewContext
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \SavedChart.created_on, ascending: false)],
        animation: .default)
    private var savedCharts: FetchedResults<SavedChart>
    
    let useNavigationView: Bool
    
    init(useNavigationView: Bool = true) {
        self.useNavigationView = useNavigationView
    }
    
    var body: some View {
        if useNavigationView {
            NavigationView {
                List {
                    // Standard Reports Section
                    Section(header: Text("Standard Reports").foregroundColor(.appSoftBlack)) {
                        NavigationLink("Progress Report") { ProgressReportView() }
                            .foregroundColor(.appPrimaryAccent)
                        NavigationLink("Club Distance Report") { ClubDistancesView() }
                            .foregroundColor(.appPrimaryAccent)
                    }
                    
                    // Cheat Sheets Section
                    Section(header: Text("Cheat Sheets").foregroundColor(.appSoftBlack)) {
                        NavigationLink("Club Distances") { 
                            ClubCheatSheetView()
                        }
                        .foregroundColor(.appPrimaryAccent)
                    }
                    
                    // Chart Builder Section
                    Section(header: Text("Chart Builder").foregroundColor(.appSoftBlack)) {
                        NavigationLink("Full Shot Chart") { ChartBuilderView(chartType: .fullShot) }
                            .foregroundColor(.appPrimaryAccent)
                        NavigationLink("Wedge Chart") { ChartBuilderView(chartType: .wedge) }
                            .foregroundColor(.appPrimaryAccent)
                        NavigationLink("Chipping Chart") { ChartBuilderView(chartType: .chipping) }
                            .foregroundColor(.appPrimaryAccent)
                        NavigationLink("Putting Chart") { ChartBuilderView(chartType: .putting) }
                            .foregroundColor(.appPrimaryAccent)
                    }
                    
                    // Saved Charts Section
                    Section(header: Text("Saved Charts").foregroundColor(.appSoftBlack)) {
                        if savedCharts.isEmpty {
                            ContentUnavailableView("No Saved Charts", systemImage: "chart.bar.xaxis", description: Text("Create charts to see them here."))
                                .foregroundColor(.appRichAccent)
                        } else {
                            ForEach(savedCharts) { chart in
                                SavedChartRowView(chart: chart)
                            }
                            .onDelete(perform: deleteCharts)
                        }
                    }
                }
                .background(Color.appCreamyWhite)
                .navigationTitle("Insights")
                .navigationBarTitleDisplayMode(.large)
                .toolbarColorScheme(.dark, for: .navigationBar)
                .toolbarBackground(Color.appSkyBlue, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
            }
        } else {
            List {
                // Standard Reports Section
                Section(header: Text("Standard Reports").foregroundColor(.appSoftBlack)) {
                    NavigationLink("Progress Report") { ProgressReportView() }
                        .foregroundColor(.appPrimaryAccent)
                    NavigationLink("Club Distance Report") { ClubDistancesView() }
                        .foregroundColor(.appPrimaryAccent)
                }
                
                // Cheat Sheets Section
                Section(header: Text("Cheat Sheets").foregroundColor(.appSoftBlack)) {
                    NavigationLink("Club Distances") { 
                        ClubCheatSheetView()
                    }
                    .foregroundColor(.appPrimaryAccent)
                }
                
                // Chart Builder Section
                Section(header: Text("Chart Builder").foregroundColor(.appSoftBlack)) {
                    NavigationLink("Full Shot Chart") { ChartBuilderView(chartType: .fullShot) }
                        .foregroundColor(.appPrimaryAccent)
                    NavigationLink("Wedge Chart") { ChartBuilderView(chartType: .wedge) }
                        .foregroundColor(.appPrimaryAccent)
                    NavigationLink("Chipping Chart") { ChartBuilderView(chartType: .chipping) }
                        .foregroundColor(.appPrimaryAccent)
                    NavigationLink("Putting Chart") { ChartBuilderView(chartType: .putting) }
                        .foregroundColor(.appPrimaryAccent)
                }
                
                // Saved Charts Section
                Section(header: Text("Saved Charts").foregroundColor(.appSoftBlack)) {
                    if savedCharts.isEmpty {
                        ContentUnavailableView("No Saved Charts", systemImage: "chart.bar.xaxis", description: Text("Create charts to see them here."))
                            .foregroundColor(.appRichAccent)
                    } else {
                        ForEach(savedCharts) { chart in
                            SavedChartRowView(chart: chart)
                        }
                        .onDelete(perform: deleteCharts)
                    }
                }
            }
            .background(Color.appCreamyWhite)
            .navigationTitle("Insights")
            .navigationBarTitleDisplayMode(.large)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(Color.appSkyBlue, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
    }
    
    private func deleteCharts(offsets: IndexSet) {
        withAnimation {
            offsets.map { savedCharts[$0] }.forEach(viewContext.delete)
            
            do {
                try viewContext.save()
            } catch {
                let nsError = error as NSError
                print("Error deleting chart: \(nsError), \(nsError.userInfo)")
            }
        }
    }
}

// MARK: - Supporting Views

struct SavedChartDetailView: View {
    @Environment(\.managedObjectContext) private var viewContext
    let chart: SavedChart
    
    var body: some View {
        let allShots = fetchAllShots()
        ChartView(viewModel: ChartViewModel(allShots: allShots, savedChart: chart, context: viewContext))
    }
    
    private func fetchAllShots() -> [Shot] {
        let request: NSFetchRequest<Shot> = Shot.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Shot.created_on, ascending: false)]
        do {
            return try viewContext.fetch(request)
        } catch {
            print("Failed to fetch shots: \(error)")
            return []
        }
    }
}

struct SavedChartRowView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @ObservedObject var chart: SavedChart
    
    var body: some View {
        NavigationLink(destination: SavedChartDetailView(chart: chart)) {
            HStack(spacing: 16) {
                chartIcon(for: chart)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 40, height: 40)
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(chart.name ?? "Untitled Chart")
                        .font(.headline)
                        .foregroundColor(.appSoftBlack)
                    Text(chartTypeName(for: chart))
                        .font(.subheadline)
                        .foregroundColor(.appSoftBlack.opacity(0.8))
                }
            }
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
}

#Preview {
    InsightsView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
