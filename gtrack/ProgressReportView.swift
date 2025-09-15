//
//  ProgressReportView.swift
//  gtrack
//
//  Created by Will Wagner on 10/26/25.
//

import SwiftUI
import CoreData

struct ProgressReportView: View {
    @Environment(\.managedObjectContext) private var viewContext
    
    @State private var excludePracticeShots = false
    @AppStorage("trendTrackingPeriod") private var trendTrackingPeriod: Int = 14
    @State private var drivingExpanded: Bool = false
    @State private var approachExpanded: Bool = false
    @State private var wedgeExpanded: Bool = false
    @State private var chippingExpanded: Bool = false
    @State private var puttingExpanded: Bool = false
    @State private var pdfURL: URL?
    
    
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Shot.created_on, ascending: false)])
    private var allShots: FetchedResults<Shot>
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Club.order, ascending: true)],
        predicate: NSPredicate(format: "club_type == %d", ClubType.driver)
    )
    private var drivers: FetchedResults<Club>
    
    private var filteredShots: [Shot] {
        if excludePracticeShots {
            return allShots.filter { shot in
                guard let game = shot.game else { return false }
                let category = game.category
                return category == GameCategory.tournament || category == GameCategory.casual
            }
        } else {
            return Array(allShots)
        }
    }
    
    private var shotsByDriver: [Club: [Shot]] {
        Dictionary(grouping: filteredShots.filter { $0.club?.club_type == ClubType.driver }) { $0.club! }
    }
    
    private var approachShots: [Shot] {
        let woodIronPredicate = NSPredicate(format: "club.club_type IN {%d, %d}", ClubType.wood, ClubType.iron)
        let wedgePredicate = NSPredicate(format: "club.club_type == %d AND type == %d", ClubType.wedge, ShotType.approach)
        let compoundPredicate = NSCompoundPredicate(orPredicateWithSubpredicates: [woodIronPredicate, wedgePredicate])
        
        return filteredShots.filter { compoundPredicate.evaluate(with: $0) }
    }

    private var wedgeShots: [Shot] {
        filteredShots.filter { $0.type == ShotType.wedge }
    }

    private var chippingShots: [Shot] {
        filteredShots.filter { $0.type == ShotType.chip }
    }

    private var puttingShots: [Shot] {
        filteredShots.filter { $0.type == ShotType.putt }
    }
    
    private var allSectionsExpanded: Bool {
        drivingExpanded && approachExpanded && wedgeExpanded && chippingExpanded && puttingExpanded
    }
    
    var body: some View {
        List {
            DrivingPerformanceSection(
                drivers: Array(drivers),
                shotsByDriver: shotsByDriver,
                trendPeriod: trendTrackingPeriod,
                isExpanded: $drivingExpanded
            )
            .listRowInsets(EdgeInsets())
            .padding(.top)
            .padding(.horizontal)
            .padding(.bottom)

            ApproachPerformanceView(
                shots: approachShots,
                isExpanded: $approachExpanded
            )
            .listRowInsets(EdgeInsets())
            .padding(.horizontal)
            .padding(.bottom)

            WedgePerformanceView(
                shots: wedgeShots,
                isExpanded: $wedgeExpanded
            )
            .listRowInsets(EdgeInsets())
            .padding(.horizontal)
            .padding(.bottom)
            
            ChippingPerformanceView(
                shots: chippingShots,
                isExpanded: $chippingExpanded
            )
            .listRowInsets(EdgeInsets())
            .padding(.horizontal)
            .padding(.bottom)
            
            PuttingPerformanceView(
                shots: puttingShots,
                isExpanded: $puttingExpanded
            )
            .listRowInsets(EdgeInsets())
            .padding(.horizontal)
            .padding(.bottom)
        }
        .listStyle(PlainListStyle())
        .background(Color.appCreamyWhite)
        .navigationTitle("Progress Report")
        .navigationBarTitleDisplayMode(.large)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color.appSkyBlue, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack {
                    Menu {
                        Button(allSectionsExpanded ? "Collapse All" : "Expand All") {
                            if allSectionsExpanded {
                                collapseAll()
                            } else {
                                expandAll()
                            }
                        }
                        Toggle("Exclude Practice Shots", isOn: $excludePracticeShots)
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                    }

                    Button(action: {
                        exportToPDF()
                    }) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
        }
        .sheet(isPresented: Binding<Bool>(
            get: { self.pdfURL != nil },
            set: { if !$0 { self.pdfURL = nil } }
        )) {
            if let url = pdfURL {
                ShareSheet(activityItems: [url])
            }
        }
    }

    @MainActor
    private func exportToPDF() {
        let pdfView = ProgressReportPDFView(
            drivers: Array(drivers),
            shotsByDriver: shotsByDriver,
            approachShots: approachShots,
            wedgeShots: wedgeShots,
            chippingShots: chippingShots,
            puttingShots: puttingShots,
            trendPeriod: trendTrackingPeriod
        )

        let hostingController = UIHostingController(rootView: pdfView)
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first(where: { $0.isKeyWindow }) else { return }
        let view = hostingController.view!
        view.backgroundColor = .white

        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        
        view.frame = CGRect(x: 0, y: -window.bounds.height, width: pageRect.width, height: 0)
        
        let fittingSize = view.sizeThatFits(CGSize(width: pageRect.width, height: .greatestFiniteMagnitude))
        view.frame.size = fittingSize
        
        window.addSubview(view)

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        let url = URL.documentsDirectory.appending(path: "ProgressReport.pdf")

        do {
            try renderer.writePDF(to: url) { context in
                let totalHeight = fittingSize.height
                var yOffset: CGFloat = 0

                while yOffset < totalHeight {
                    context.beginPage()
                    context.cgContext.saveGState()
                    context.cgContext.translateBy(x: 0, y: -yOffset)
                    view.layer.render(in: context.cgContext)
                    context.cgContext.restoreGState()
                    yOffset += pageRect.height
                }
            }
            self.pdfURL = url
        } catch {
            print("Failed to create PDF: \(error)")
        }
        
        view.removeFromSuperview()
    }
    
    private func expandAll() {
        withAnimation {
            drivingExpanded = true
            approachExpanded = true
            wedgeExpanded = true
            chippingExpanded = true
            puttingExpanded = true
        }
    }

    private func collapseAll() {
        withAnimation {
            drivingExpanded = false
            approachExpanded = false
            wedgeExpanded = false
            chippingExpanded = false
            puttingExpanded = false
        }
    }
}

struct ClubPerformance {
    let club: Club
    let shots: [Shot]
    let trendPeriod: Int
    
    var shotCount: Int { shots.count }
    var avgDistance: Double { calculateAverageDistance(for: shots) }
    var maxDistance: Double { calculateMaxDistance(for: shots) }
    var avgMiss: Double { calculateAverageMiss(for: shots) }
    var dispersion: Double { calculateDispersion(for: shots) }
    var strokesGained: Double { calculateAverageStrokesGained(for: shots) }
    var wellStruckPercentage: Double { calculateWellStruckPercentage(for: shots) }
    
    var trends: ClubTrends {
        let recentCutoff = Calendar.current.date(byAdding: .day, value: -trendPeriod, to: Date())!
        let previousCutoff = Calendar.current.date(byAdding: .day, value: -(trendPeriod * 2), to: Date())!

        let recentShots = shots.filter { $0.created_on! > recentCutoff }
        let previousShots = shots.filter { $0.created_on! <= recentCutoff && $0.created_on! > previousCutoff }
        
        let hasPreviousData = !previousShots.isEmpty

        let recentAvgDist = calculateAverageDistance(for: recentShots)
        let prevAvgDist = hasPreviousData ? calculateAverageDistance(for: previousShots) : recentAvgDist
        let avgDistChange = recentAvgDist - prevAvgDist
        
        let recentMaxDist = calculateMaxDistance(for: recentShots)
        let prevMaxDist = hasPreviousData ? calculateMaxDistance(for: previousShots) : recentMaxDist
        let maxDistChange = recentMaxDist - prevMaxDist
        
        let recentAvgMiss = calculateAverageMiss(for: recentShots)
        let prevAvgMiss = hasPreviousData ? calculateAverageMiss(for: previousShots) : recentAvgMiss
        let avgMissChange = recentAvgMiss - prevAvgMiss

        let recentDispersion = calculateDispersion(for: recentShots)
        let prevDispersion = hasPreviousData ? calculateDispersion(for: previousShots) : recentDispersion
        let dispersionChange = recentDispersion - prevDispersion
        
        let recentAvgSG = calculateAverageStrokesGained(for: recentShots)
        let prevAvgSG = hasPreviousData ? calculateAverageStrokesGained(for: previousShots) : recentAvgSG
        let avgSGChange = recentAvgSG - prevAvgSG
        
        let recentWellStruck = calculateWellStruckPercentage(for: recentShots)
        let prevWellStruck = hasPreviousData ? calculateWellStruckPercentage(for: previousShots) : recentWellStruck
        let wellStruckChange = recentWellStruck - prevWellStruck

        return ClubTrends(
            hasPreviousData: hasPreviousData,
            avgDistanceChange: avgDistChange,
            maxDistanceChange: maxDistChange,
            avgMissChange: avgMissChange,
            dispersionChange: dispersionChange,
            avgSGChange: avgSGChange,
            wellStruckPercentageChange: wellStruckChange
        )
    }
}

struct DrivingPerformanceSection: View {
    let drivers: [Club]
    let shotsByDriver: [Club: [Shot]]
    let trendPeriod: Int
    @Binding var isExpanded: Bool
    
    private var allShots: [Shot] {
        shotsByDriver.values.flatMap { $0 }
    }
    
    private var averageStrokesGained: Double {
        calculateAverageStrokesGained(for: allShots)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 16) {
                Image("DriverIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
                    .background(Color.white)
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Driving Performance")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                    Text(String(format: "Strokes Gained: %.2f", averageStrokesGained))
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.8))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundColor(.white)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color.appPrimaryAccent)
            .onTapGesture {
                withAnimation {
                    isExpanded.toggle()
                }
            }

            // Driver Details
            if isExpanded {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(drivers) { driver in
                        if let shots = shotsByDriver[driver], !shots.isEmpty {
                            DriverPerformanceStatsView(
                                shots: shots,
                                clubName: driver.name ?? "Driver",
                                trendPeriod: trendPeriod
                            )
                        }
                    }
                }
                .padding()

                // Trends Header
                VStack(alignment: .leading) {
                    Text("Trends")
                        .font(.title3).fontWeight(.semibold)
                    Text("(last \(trendPeriod) days vs. previous \(trendPeriod))")
                        .font(.caption)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(Color.appPrimaryAccent)
                
                // Trends Details
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(drivers) { driver in
                        if let shots = shotsByDriver[driver], !shots.isEmpty {
                            DriverPerformanceTrendsView(
                                shots: shots,
                                clubName: driver.name ?? "Driver",
                                trendPeriod: trendPeriod
                            )
                        }
                    }
                }
                .padding()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.appPrimaryAccent, lineWidth: 2)
        )
    }
}

struct DriverPerformanceStatsView: View {
    let shots: [Shot]
    let clubName: String
    let trendPeriod: Int
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(clubName) (\(recentShots.count) shots)")
                .font(.title3).fontWeight(.semibold)
                .foregroundColor(.appPrimaryAccent)
            
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                StatView(title: "Avg Distance", value: String(format: "%.1f yds", currentStats.avgDistance))
                StatView(title: "Max Distance", value: String(format: "%.1f yds", currentStats.maxDistance))
                StatView(title: "Avg Miss", value: String(format: "%.1f yds %@", abs(currentStats.avgMiss), currentStats.avgMiss >= 0 ? "Right" : "Left"))
                StatView(title: "Dispersion", value: String(format: "%.1f yds", currentStats.dispersion))
                StatView(title: "Strokes Gained", value: String(format: "%.2f", currentStats.avgSG))
                StatView(title: "Well Struck", value: String(format: "%.1f%%", currentStats.wellStruckPercentage))
            }
        }
    }
    
    private var recentShots: [Shot] {
        let recentCutoff = Calendar.current.date(byAdding: .day, value: -trendPeriod, to: Date())!
        return shots.filter { $0.created_on! > recentCutoff }
    }
    
    private var currentStats: CurrentStats {
        return CurrentStats(
            avgDistance: calculateAverageDistance(for: recentShots),
            maxDistance: calculateMaxDistance(for: recentShots),
            avgMiss: calculateAverageMiss(for: recentShots),
            dispersion: calculateDispersion(for: recentShots),
            avgSG: calculateAverageStrokesGained(for: recentShots),
            wellStruckPercentage: calculateWellStruckPercentage(for: recentShots)
        )
    }
}

struct DriverPerformanceTrendsView: View {
    let shots: [Shot]
    let clubName: String
    let trendPeriod: Int
    
    var body: some View {
        VStack(alignment: .leading) {
            Text(clubName)
                .font(.title3).fontWeight(.semibold)
                .foregroundColor(.appPrimaryAccent)
            
            VStack(alignment: .leading, spacing: 12) {
                TrendView(metric: "Avg Distance", change: trends.avgDistanceChange, unit: "yds", positiveIsGood: true)
                TrendView(metric: "Max Distance", change: trends.maxDistanceChange, unit: "yds", positiveIsGood: true)
                TrendView(metric: "Avg Miss", change: trends.avgMissChange, unit: "yds", positiveIsGood: false)
                TrendView(metric: "Dispersion", change: trends.dispersionChange, unit: "yds", positiveIsGood: false)
                TrendView(metric: "Strokes Gained", change: trends.avgSGChange, unit: "", positiveIsGood: true)
                TrendView(metric: "Well Struck", change: trends.wellStruckPercentageChange, unit: "%", positiveIsGood: true)
            }
        }
    }

    private var trends: DrivingTrends {
        let recentCutoff = Calendar.current.date(byAdding: .day, value: -trendPeriod, to: Date())!
        let previousCutoff = Calendar.current.date(byAdding: .day, value: -(trendPeriod * 2), to: Date())!

        let recentShots = shots.filter { $0.created_on! > recentCutoff }
        let previousShots = shots.filter { $0.created_on! <= recentCutoff && $0.created_on! > previousCutoff }
        
        let hasPreviousData = !previousShots.isEmpty

        let recentAvgDist = calculateAverageDistance(for: recentShots)
        let prevAvgDist = hasPreviousData ? calculateAverageDistance(for: previousShots) : recentAvgDist
        let avgDistChange = recentAvgDist - prevAvgDist

        let recentMaxDist = calculateMaxDistance(for: recentShots)
        let prevMaxDist = hasPreviousData ? calculateMaxDistance(for: previousShots) : recentMaxDist
        let maxDistChange = recentMaxDist - prevMaxDist

        let recentAvgMiss = calculateAverageMiss(for: recentShots)
        let prevAvgMiss = hasPreviousData ? calculateAverageMiss(for: previousShots) : recentAvgMiss
        let avgMissChange = recentAvgMiss - prevAvgMiss

        let recentDispersion = calculateDispersion(for: recentShots)
        let prevDispersion = hasPreviousData ? calculateDispersion(for: previousShots) : recentDispersion
        let dispersionChange = recentDispersion - prevDispersion
        
        let recentAvgSG = calculateAverageStrokesGained(for: recentShots)
        let prevAvgSG = hasPreviousData ? calculateAverageStrokesGained(for: previousShots) : recentAvgSG
        let avgSGChange = recentAvgSG - prevAvgSG
        
        let recentWellStruck = calculateWellStruckPercentage(for: recentShots)
        let prevWellStruck = hasPreviousData ? calculateWellStruckPercentage(for: previousShots) : recentWellStruck
        let wellStruckChange = recentWellStruck - prevWellStruck

        return DrivingTrends(
            hasPreviousData: hasPreviousData,
            avgDistanceChange: avgDistChange,
            maxDistanceChange: maxDistChange,
            avgMissChange: avgMissChange,
            dispersionChange: dispersionChange,
            avgSGChange: avgSGChange,
            wellStruckPercentageChange: wellStruckChange
        )
    }
}


 
struct ClubTrends {
    let hasPreviousData: Bool
    let avgDistanceChange: Double
    let maxDistanceChange: Double
    let avgMissChange: Double
    let dispersionChange: Double
    let avgSGChange: Double
    let wellStruckPercentageChange: Double
}

struct DrivingTrends {
    let hasPreviousData: Bool
    let avgDistanceChange: Double
    let maxDistanceChange: Double
    let avgMissChange: Double
    let dispersionChange: Double
    let avgSGChange: Double
    let wellStruckPercentageChange: Double
}

struct CurrentStats {
    let avgDistance: Double
    let maxDistance: Double
    let avgMiss: Double
    let dispersion: Double
    let avgSG: Double
    let wellStruckPercentage: Double
}

struct StatView: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundColor(.appRichAccent)
            Text(value)
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundColor(.appPrimaryAccent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TrendView: View {
    let metric: String
    let change: Double
    let unit: String
    let positiveIsGood: Bool

    var body: some View {
        HStack {
            Text(metric)
                .foregroundColor(.appPrimaryAccent)
            Spacer()
            HStack(spacing: 4) {
                Image(systemName: iconName)
                    .foregroundColor(iconColor)
                Text(trendString)
                    .foregroundColor(.appRichAccent)
            }
        }
    }
    
    private var trendString: String {
        let value = abs(change)
        let direction = change > 0 ? "more" : "less"
        if unit == "%" {
            return String(format: "%.1f%@ %@", value, unit, direction)
        }
        return String(format: "%.1f %@ %@", value, unit, direction)
    }
    
    private var iconName: String {
        if change.isZero {
            return "minus.circle"
        }
        let isGood = positiveIsGood ? (change > 0) : (change < 0)
        return isGood ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill"
    }
    
    private var iconColor: Color {
        if change.isZero {
            return .appNeutralStone
        }
        let isGood = positiveIsGood ? (change > 0) : (change < 0)
        return isGood ? .green : .red
    }
}

struct ProgressCategoryCard: View {
    let title: String
    let description: String
    let color: Color
    let icon: String
    
    var body: some View {
        HStack(spacing: 16) {
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: 50, height: 50)
                .clipShape(Circle())
                .background(Color.white)
                .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(.appSoftBlack)
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.appSoftBlack.opacity(0.8))
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .font(.title2)
                .foregroundColor(.appSoftBlack)
        }
        .padding(.vertical, 8)
    }
}

