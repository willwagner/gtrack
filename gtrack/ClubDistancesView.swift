import SwiftUI
import Charts
import CoreData

struct ClubDistancesView: View {
    @FetchRequest(
        sortDescriptors: [
            NSSortDescriptor(keyPath: \Club.club_type, ascending: true),
            NSSortDescriptor(keyPath: \Club.order, ascending: true)
        ],
        predicate: NSPredicate(format: "is_owned == true AND name != 'Putter'")
    )
    private var clubs: FetchedResults<Club>

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                ForEach(clubs) { club in
                    ClubReportCard(club: club)
                }
            }
        }
        .navigationTitle("Club Distances")
    }
}

struct ClubReportCard: View {
    @ObservedObject var club: Club
    
    // Fetch all shots for this specific club, including mis-hits, to calculate 'Well Struck %'
    @FetchRequest private var allShots: FetchedResults<Shot>
    
    private var wellStruckShots: [Shot] {
        allShots.filter { $0.outcome == 1 }
    }
    
    private var shotsToAnalyze: [Shot] {
        Array(wellStruckShots.prefix(50))
    }
    
    private var wellStruckPercentage: Double {
        guard !allShots.isEmpty else { return 0 }
        return (Double(wellStruckShots.count) / Double(allShots.count)) * 100
    }

    struct Stats {
        let avgDistance: Double
        let avgSideMiss: Double
        let dispersionWidth: Double
        let dispersionHeight: Double
        let avgSG: Double
    }

    init(club: Club) {
        self.club = club
        // Fetch all shots for this club, excluding special shot types, but including mis-hits
        _allShots = FetchRequest<Shot>(
            sortDescriptors: [NSSortDescriptor(keyPath: \Shot.created_on, ascending: false)],
            predicate: NSPredicate(format: "club == %@ AND type != %d AND type != %d AND type != %d", club, ShotType.putt, ShotType.chip, ShotType.wedge)
        )
    }
    
    var body: some View {
        let stats = calculateStats()
        
        VStack(alignment: .leading, spacing: 10) {
            ClubStatisticsView(
                clubName: club.name ?? "Unknown Club",
                shotCount: shotsToAnalyze.count,
                wellStruckPercentage: wellStruckPercentage,
                stats: stats
            )
            
            if shotsToAnalyze.isEmpty {
                Text("No data available for well-struck shots.")
                    .foregroundColor(.secondary)
                    .padding(.top, 4)
            } else {
                chartView(stats: stats)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(10)
    }
    
    private func calculateStats() -> Stats {
        let calculatedStats = Shot.calculateStats(for: shotsToAnalyze, chartType: .fullShot)
        
        let totalSG = shotsToAnalyze.reduce(0) { sum, shot in
            sum + StrokesGainedCalculator.shared.calculateSG(shot: shot)
        }
        let avgSG = shotsToAnalyze.isEmpty ? 0 : totalSG / Double(shotsToAnalyze.count)

        return Stats(
            avgDistance: calculatedStats.avgDistance,
            avgSideMiss: calculatedStats.avgLateral,
            dispersionWidth: calculatedStats.lateralDispersionWidth,
            dispersionHeight: calculatedStats.verticalDispersionHeight,
            avgSG: avgSG
        )
    }
    
    private func chartView(stats: Stats) -> some View {
        // Determine the required radius to fit both shots and the dispersion oval in a square plot.
        let shots = shotsToAnalyze
        
        // Horizontal radius calculation
        let maxAbsSideMiss = shots.map { Double(abs($0.result_side)) }.max() ?? 0
        let requiredXRadius = abs(stats.avgSideMiss) + stats.dispersionWidth / 2
        let horizontalRadius = max(maxAbsSideMiss, requiredXRadius)

        // Vertical radius calculation
        let verticalDistances = shots.map { Double($0.adjustedDistance) }
        let maxVDistFromAvg = verticalDistances.map { abs($0 - stats.avgDistance) }.max() ?? 0
        let requiredYRadius = stats.dispersionHeight / 2
        let verticalRadius = max(maxVDistFromAvg, requiredYRadius)
        
        // Use the larger of the two radii to ensure a square plot that fits everything, plus a 10% buffer.
        let finalRadius = max(horizontalRadius, verticalRadius) * 1.1

        return Chart {
            dispersionOval(stats: stats)
            shotPoints()
        }
        .chartPlotStyle { plotArea in
            plotArea.aspectRatio(1, contentMode: .fit)
                .border(Color.secondary, width: 1)
        }
        .frame(height: 300)
        .chartXAxis { chartXAxisMarks }
        .chartYAxis { chartYAxisMarks }
        .chartXScale(domain: -finalRadius...finalRadius)
        .chartYScale(domain: (stats.avgDistance - finalRadius)...(stats.avgDistance + finalRadius))
    }

    private func dispersionOval(stats: Stats) -> some ChartContent {
        let centerX = stats.avgSideMiss
        let centerY = stats.avgDistance
        let width = stats.dispersionWidth
        let height = stats.dispersionHeight
        
        return RectangleMark(
            xStart: .value("xStart", centerX - width / 2),
            xEnd: .value("xEnd", centerX + width / 2),
            yStart: .value("yStart", centerY - height / 2),
            yEnd: .value("yEnd", centerY + height / 2)
        )
        .foregroundStyle(.clear)
        .annotation(position: .overlay) {
            Ellipse().strokeBorder(lineWidth: 2).foregroundColor(.secondary)
        }
    }

    private func shotPoints() -> some ChartContent {
        ForEach(shotsToAnalyze) { shot in
            PointMark(
                x: .value("Side Miss", Double(shot.result_side)),
                y: .value("Adjusted Distance", shot.adjustedDistance)
            )
        }
    }

    private var chartXAxisMarks: some AxisContent {
        AxisMarks(values: .automatic) { value in
            if let xValue = value.as(Double.self) {
                AxisGridLine()
                AxisTick()
                AxisValueLabel { Text("\(abs(xValue), specifier: "%.0f") yds") }
            }
        }
    }
    
    private var chartYAxisMarks: some AxisContent {
        AxisMarks(values: .automatic) { value in
            if let yValue = value.as(Double.self) {
                AxisGridLine()
                AxisTick()
                AxisValueLabel { Text("\(yValue, specifier: "%.0f") yds") }
            }
        }
    }
}

struct ClubStatisticsView: View {
    let clubName: String
    let shotCount: Int
    let wellStruckPercentage: Double
    let stats: ClubReportCard.Stats

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(clubName)
                    .font(.title2)
                    .fontWeight(.bold)
                if shotCount > 0 {
                    Text("(\(shotCount) shots)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            
            if shotCount > 0 {
                Text("Well Struck: \(wellStruckPercentage, specifier: "%.0f")%")
                    .font(.subheadline)
                Text("Calculated Distance: \(stats.avgDistance, specifier: "%.0f") yds")
                    .font(.subheadline)
                Text("Calculated Offset: \(abs(stats.avgSideMiss), specifier: "%.1f") yds \(stats.avgSideMiss < 0 ? "Left" : "Right")")
                    .font(.subheadline)
                Text("Dispersion: \(stats.dispersionWidth, specifier: "%.1f") yds (W) x \(stats.dispersionHeight, specifier: "%.1f") yds (H)")
                    .font(.subheadline)
                Text("Average SG: \(stats.avgSG, specifier: "%.2f")")
                    .font(.subheadline)
            }
        }
    }
}

fileprivate struct PreviewHelper {
    let context: NSManagedObjectContext
    init() {
        self.context = PersistenceController.preview.container.viewContext
        // ... setup preview data ...
    }
}

#Preview {
    let helper = PreviewHelper()
    return NavigationView {
        ClubDistancesView()
            .environment(\.managedObjectContext, helper.context)
    }
}
