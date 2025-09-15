import SwiftUI
import CoreData

// MARK: - Data Models for PDF
fileprivate struct PreviousPerformance {
    let avgProximity: Double
    let avgStrokesGained: Double
    let makePercentage: Double
}

struct ShotTypePerformance {
    let shots: [Shot]
    let trendPeriod: Int
    var avgProximity: Double {
        let validShots = shots.filter { $0.result_distance > 0 }; guard !validShots.isEmpty else { return 0 }
        return Double(validShots.reduce(0) { $0 + $1.result_distance }) / Double(validShots.count) / 12
    }
    var avgStrokesGained: Double { calculateAverageStrokesGained(for: shots) }
    var makePercentage: Double {
        let putts = shots.filter { $0.type == ShotType.putt }; guard !putts.isEmpty else { return 0 }
        return (Double(putts.filter { $0.result_distance == 0 }.count) / Double(putts.count)) * 100
    }
    
    private func getPreviousPerformance(from previousShots: [Shot]) -> PreviousPerformance {
        let validProximityShots = previousShots.filter{ $0.result_distance > 0 }
        let avgProximity = !validProximityShots.isEmpty ? Double(validProximityShots.reduce(0) { $0 + $1.result_distance }) / Double(validProximityShots.count) / 12 : 0
        
        let avgStrokesGained = calculateAverageStrokesGained(for: previousShots)
        
        let putts = previousShots.filter { $0.type == ShotType.putt }
        let madePutts = putts.filter { $0.result_distance == 0 }.count
        let makePercentage = !putts.isEmpty ? (Double(madePutts) / Double(putts.count)) * 100 : 0
        
        return PreviousPerformance(avgProximity: avgProximity, avgStrokesGained: avgStrokesGained, makePercentage: makePercentage)
    }

    var trends: ShotTypeTrends {
        let recentCutoff = Calendar.current.date(byAdding: .day, value: -trendPeriod, to: Date())!
        let previousCutoff = Calendar.current.date(byAdding: .day, value: -(trendPeriod * 2), to: Date())!
        let recentShots = shots.filter { $0.created_on! > recentCutoff }
        let previousShots = shots.filter { $0.created_on! <= recentCutoff && $0.created_on! > previousCutoff }
        
        let hasPreviousData = !previousShots.isEmpty

        let recentPerf = ShotTypePerformance(shots: recentShots, trendPeriod: trendPeriod)
        let prevPerf = hasPreviousData ? getPreviousPerformance(from: previousShots) : nil
        
        let avgProximityChange = recentPerf.avgProximity - (prevPerf?.avgProximity ?? recentPerf.avgProximity)
        let avgStrokesGainedChange = recentPerf.avgStrokesGained - (prevPerf?.avgStrokesGained ?? recentPerf.avgStrokesGained)
        let makePercentageChange = recentPerf.makePercentage - (prevPerf?.makePercentage ?? recentPerf.makePercentage)
        
        return ShotTypeTrends(
            hasPreviousData: hasPreviousData,
            avgProximityChange: avgProximityChange,
            avgStrokesGainedChange: avgStrokesGainedChange,
            makePercentageChange: makePercentageChange
        )
    }
}

struct ShotTypeTrends {
    let hasPreviousData: Bool
    let avgProximityChange: Double
    let avgStrokesGainedChange: Double
    let makePercentageChange: Double
}

struct ProgressReportPDFView: View {
    var drivers: [Club]
    var shotsByDriver: [Club: [Shot]]
    var approachShots: [Shot]
    var wedgeShots: [Shot]
    var chippingShots: [Shot]
    var puttingShots: [Shot]
    var trendPeriod: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Progress Report")
                .font(.largeTitle)
                .fontWeight(.bold)
                .padding(.bottom, 20)

            if !drivers.isEmpty {
                PDFDrivingSection(drivers: drivers, shotsByDriver: shotsByDriver, trendPeriod: trendPeriod)
            }
            if !approachShots.isEmpty {
                PDFApproachSection(approachShots: approachShots, trendPeriod: trendPeriod)
            }
            if !wedgeShots.isEmpty {
                PDFWedgeSection(wedgeShots: wedgeShots, trendPeriod: trendPeriod)
            }
            if !chippingShots.isEmpty {
                PDFChippingSection(chippingShots: chippingShots, trendPeriod: trendPeriod)
            }
            if !puttingShots.isEmpty {
                PDFPuttingSection(puttingShots: puttingShots, trendPeriod: trendPeriod)
            }
        }
        .padding(40)
    }
}

// MARK: - PDF Section Views

struct PDFDrivingSection: View {
    var drivers: [Club]
    var shotsByDriver: [Club: [Shot]]
    var trendPeriod: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("Driving Performance")
                .font(.title)
                .fontWeight(.bold)
            
            ForEach(drivers.sorted(by: { $0.order < $1.order })) { driver in
                if let shots = shotsByDriver[driver], !shots.isEmpty {
                    let p = ClubPerformance(club: driver, shots: shots, trendPeriod: trendPeriod)
                    VStack(alignment: .leading, spacing: 10) {
                        Text(p.club.name ?? "Driver")
                            .font(.headline)
                        PDFStatsTrendsView(stats: getDrivingStats(for: p), trends: getDrivingTrends(for: p))
                    }.padding(.bottom, 10)
                }
            }
        }
    }
    
    private func getDrivingStats(for p: ClubPerformance) -> [(String, String)] {
        [("Avg Distance", String(format: "%.1f yds", p.avgDistance)),("Max Distance", String(format: "%.1f yds", p.maxDistance)), ("Avg Miss", String(format: "%.1f yds", p.avgMiss)), ("Dispersion", String(format: "%.1f yds", p.dispersion)), ("Strokes Gained", String(format: "%.2f", p.strokesGained)), ("Well Struck", String(format: "%.1f%%", p.wellStruckPercentage))]
    }
    
    private func getDrivingTrends(for p: ClubPerformance) -> [(String, String)] {
        if !p.trends.hasPreviousData {
            return [("Avg Distance", "N/A"), ("Max Distance", "N/A"),("Avg Miss", "N/A"), ("Dispersion", "N/A"), ("Strokes Gained", "N/A"), ("Well Struck", "N/A")]
        }
        return [("Avg Distance", String(format: "%+.1f yds", p.trends.avgDistanceChange)), ("Max Distance", String(format: "%+.1f yds", p.trends.maxDistanceChange)),("Avg Miss", String(format: "%+.1f yds", p.trends.avgMissChange)), ("Dispersion", String(format: "%+.1f yds", p.trends.dispersionChange)), ("Strokes Gained", String(format: "%+.2f", p.trends.avgSGChange)), ("Well Struck", String(format: "%+.1f%%", p.trends.wellStruckPercentageChange))]
    }
}

struct PDFApproachSection: View {
    var approachShots: [Shot]
    var trendPeriod: Int
    
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("Approach Performance")
                .font(.title)
                .fontWeight(.bold)
            
            let clubPerformances = Dictionary(grouping: approachShots, by: { $0.club! })
                .map { ClubPerformance(club: $0.key, shots: $0.value, trendPeriod: trendPeriod) }
                .filter { $0.shotCount > 0 }
                .sorted { $0.strokesGained > $1.strokesGained }

            let bestClubs = clubPerformances.prefix(Int(ceil(Double(clubPerformances.count) * 0.25)))
            let worstClubs = clubPerformances.suffix(Int(ceil(Double(clubPerformances.count) * 0.25))).reversed()
            
            Text("Best Clubs").font(.headline)
            ForEach(Array(bestClubs), id: \.club.id) { p in
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(p.club.name ?? "") (\(p.shotCount) shots)")
                        .font(.subheadline).fontWeight(.bold)
                    PDFStatsTrendsView(stats: getDrivingStats(for: p), trends: getDrivingTrends(for: p))
                }.padding(.bottom, 10)
            }
            
            Text("Worst Clubs").font(.headline).padding(.top, 10)
            ForEach(Array(worstClubs), id: \.club.id) { p in
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(p.club.name ?? "") (\(p.shotCount) shots)")
                        .font(.subheadline).fontWeight(.bold)
                    PDFStatsTrendsView(stats: getDrivingStats(for: p), trends: getDrivingTrends(for: p))
                }.padding(.bottom, 10)
            }
        }
    }
    
    private func getDrivingStats(for p: ClubPerformance) -> [(String, String)] {
        [("Avg Distance", String(format: "%.1f yds", p.avgDistance)),("Max Distance", String(format: "%.1f yds", p.maxDistance)), ("Avg Miss", String(format: "%.1f yds", p.avgMiss)), ("Dispersion", String(format: "%.1f yds", p.dispersion)), ("Strokes Gained", String(format: "%.2f", p.strokesGained)), ("Well Struck", String(format: "%.1f%%", p.wellStruckPercentage))]
    }
    
    private func getDrivingTrends(for p: ClubPerformance) -> [(String, String)] {
        if !p.trends.hasPreviousData {
            return [("Avg Distance", "N/A"), ("Max Distance", "N/A"),("Avg Miss", "N/A"), ("Dispersion", "N/A"), ("Strokes Gained", "N/A"), ("Well Struck", "N/A")]
        }
        return [("Avg Distance", String(format: "%+.1f yds", p.trends.avgDistanceChange)), ("Max Distance", String(format: "%+.1f yds", p.trends.maxDistanceChange)),("Avg Miss", String(format: "%+.1f yds", p.trends.avgMissChange)), ("Dispersion", String(format: "%+.1f yds", p.trends.dispersionChange)), ("Strokes Gained", String(format: "%+.2f", p.trends.avgSGChange)), ("Well Struck", String(format: "%+.1f%%", p.trends.wellStruckPercentageChange))]
    }
}

struct PDFWedgeSection: View {
    var wedgeShots: [Shot]
    var trendPeriod: Int
    
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("Wedge Performance")
                .font(.title)
                .fontWeight(.bold)
            
            let buckets = [
                (120...Int.max, "120+ yds"),
                (101...120, "120-101 yds"),
                (81...100, "100-81 yds"),
                (61...80, "80-61 yds"),
                (41...60, "60-41 yds"),
                (0...40, "40- yds")
            ]
            
            ForEach(buckets, id: \.1) { (range, name) in
                let shotsInBucket = wedgeShots.filter { range.contains(Int($0.target_distance)) }
                if !shotsInBucket.isEmpty {
                    let p = ShotTypePerformance(shots: shotsInBucket, trendPeriod: trendPeriod)
                     VStack(alignment: .leading, spacing: 10) {
                        Text(name).font(.headline)
                        PDFStatsTrendsView(stats: getWedgeStats(for: p), trends: getWedgeTrends(for: p))
                    }.padding(.bottom, 10)
                }
            }
        }
    }
    
    private func getWedgeStats(for p: ShotTypePerformance) -> [(String, String)] { [("Avg Proximity", String(format: "%.1f yds", p.avgProximity)), ("Strokes Gained", String(format: "%.2f", p.avgStrokesGained))] }
    private func getWedgeTrends(for p: ShotTypePerformance) -> [(String, String)] {
        if !p.trends.hasPreviousData {
            return [("Avg Proximity", "N/A"), ("Strokes Gained", "N/A")]
        }
        return [("Avg Proximity", String(format: "%+.1f yds", p.trends.avgProximityChange)), ("Strokes Gained", String(format: "%+.2f", p.trends.avgStrokesGainedChange))]
    }
}

struct PDFChippingSection: View {
    var chippingShots: [Shot]
    var trendPeriod: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("Chipping Performance")
                .font(.title)
                .fontWeight(.bold)

            let lieTypes: [Int16: String] = [
                LieType.fairway: "Fairway",
                LieType.rough: "Rough",
                LieType.sand: "Sand",
                LieType.deepRough: "Deep Rough",
                LieType.bare: "Bare"
            ]

            ForEach(lieTypes.keys.sorted(), id: \.self) { lieType in
                let shotsInLie = chippingShots.filter { $0.lie_type == lieType }
                if let name = lieTypes[lieType], !shotsInLie.isEmpty {
                    let p = ShotTypePerformance(shots: shotsInLie, trendPeriod: trendPeriod)
                     VStack(alignment: .leading, spacing: 10) {
                        Text(name).font(.headline)
                        PDFStatsTrendsView(stats: getChippingStats(for: p), trends: getChippingTrends(for: p))
                    }.padding(.bottom, 10)
                }
            }
        }
    }
    
    private func getChippingStats(for p: ShotTypePerformance) -> [(String, String)] { [("Avg Proximity", String(format: "%.1f ft", p.avgProximity)), ("Strokes Gained", String(format: "%.2f", p.avgStrokesGained))] }
    private func getChippingTrends(for p: ShotTypePerformance) -> [(String, String)] {
        if !p.trends.hasPreviousData {
            return [("Avg Proximity", "N/A"), ("Strokes Gained", "N/A")]
        }
        return [("Avg Proximity", String(format: "%+.1f ft", p.trends.avgProximityChange)), ("Strokes Gained", String(format: "%+.2f", p.trends.avgStrokesGainedChange))]
    }
}

struct PDFPuttingSection: View {
    var puttingShots: [Shot]
    var trendPeriod: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("Putting Performance")
                .font(.title)
                .fontWeight(.bold)
            
            let buckets: [(ClosedRange<Int>, String)] = [
                (0...120, "10ft or Less"),
                (121...360, "10-30 ft"),
                (361...Int.max, "30ft and Over")
            ]
            
            ForEach(buckets, id: \.1) { (range, name) in
                let shotsInBucket = puttingShots.filter { range.contains(Int($0.target_distance)) }
                if !shotsInBucket.isEmpty {
                    let p = ShotTypePerformance(shots: shotsInBucket, trendPeriod: trendPeriod)
                    VStack(alignment: .leading, spacing: 10) {
                        Text(name).font(.headline)
                        PDFStatsTrendsView(stats: getPuttingStats(for: p), trends: getPuttingTrends(for: p))
                    }.padding(.bottom, 10)
                }
            }
        }
    }
    
    private func getPuttingStats(for p: ShotTypePerformance) -> [(String, String)] { [("Make Percentage", String(format: "%.1f%%", p.makePercentage)), ("Strokes Gained", String(format: "%.2f", p.avgStrokesGained))] }
    private func getPuttingTrends(for p: ShotTypePerformance) -> [(String, String)] {
        if !p.trends.hasPreviousData {
            return [("Make Percentage", "N/A"), ("Strokes Gained", "N/A")]
        }
        return [("Make Percentage", String(format: "%+.1f%%", p.trends.makePercentageChange)), ("Strokes Gained", String(format: "%+.2f", p.trends.avgStrokesGainedChange))]
    }
}

// MARK: - Reusable Components

struct PDFStatsTrendsView: View {
    var stats: [(String, String)]
    var trends: [(String, String)]
    
    var body: some View {
        HStack(alignment: .top, spacing: 40) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Stats").font(.subheadline).fontWeight(.bold)
                ForEach(stats, id: \.0) { stat in
                    HStack {
                        Text(stat.0)
                        Spacer()
                        Text(stat.1).fontWeight(.semibold)
                    }
                }
            }
            
            VStack(alignment: .leading, spacing: 5) {
                Text("Trends").font(.subheadline).fontWeight(.bold)
                ForEach(trends, id: \.0) { trend in
                    HStack {
                        Text(trend.0)
                        Spacer()
                        Text(trend.1).fontWeight(.semibold)
                    }
                }
            }
        }
        .font(.caption)
    }
}

