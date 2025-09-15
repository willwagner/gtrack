//
//  WedgePerformanceView.swift
//  gtrack
//
//  Created by Will Wagner on 10/26/25.
//

import SwiftUI
import CoreData

struct WedgePerformanceView: View {
    let shots: [Shot]
    @Binding var isExpanded: Bool
    @AppStorage("trendTrackingPeriod") private var trendTrackingPeriod: Int = 14

    private var performanceData: [YardageBucket] {
        YardageBucket.createBuckets(from: shots, trendPeriod: trendTrackingPeriod)
    }

    private var averageStrokesGained: Double {
        calculateAverageStrokesGained(for: shots)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 16) {
                Image("WedgeSessionIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
                    .background(Color.white)
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Wedge Performance")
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

            // Content
            if isExpanded {
                VStack(spacing: 20) {
                    if performanceData.isEmpty {
                        ContentUnavailableView("No Wedge Shots", systemImage: "figure.golf", description: Text("Hit some wedge shots to see your performance analysis here."))
                            .padding()
                    } else {
                        VStack {
                            ForEach(performanceData) { bucket in
                                WedgeBucketView(bucket: bucket)
                            }
                        }
                        .padding([.horizontal, .top])

                        WedgeTrendsView(buckets: performanceData, trendPeriod: trendTrackingPeriod)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.appPrimaryAccent, lineWidth: 2)
        )
    }
}

struct YardageBucket: Identifiable {
    let id = UUID()
    let name: String
    let range: ClosedRange<Double>
    var clubPerformances: [WedgeClubPerformance]
    var trends: WedgeBucketTrends
    
    var shotCount: Int {
        clubPerformances.reduce(0) { $0 + $1.shotCount }
    }
    
    static let buckets: [YardageBucket] = [
        YardageBucket(name: "120yds", range: 101...120, clubPerformances: [], trends: .zero),
        YardageBucket(name: "100yds", range: 81...100, clubPerformances: [], trends: .zero),
        YardageBucket(name: "80yds", range: 61...80, clubPerformances: [], trends: .zero),
        YardageBucket(name: "60yds", range: 41...60, clubPerformances: [], trends: .zero),
        YardageBucket(name: "40yds", range: 20...40, clubPerformances: [], trends: .zero)
    ]

    static func createBuckets(from shots: [Shot], trendPeriod: Int) -> [YardageBucket] {
        var results = self.buckets
        
        let shotsByBucket = Dictionary(grouping: shots) { shot -> String? in
            for bucket in results {
                if bucket.range.contains(Double(shot.target_distance)) {
                    return bucket.name
                }
            }
            return nil
        }

        for i in 0..<results.count {
            let bucketName = results[i].name
            guard let bucketShots = shotsByBucket[bucketName] else { continue }
            
            let shotsByClub = Dictionary(grouping: bucketShots) { $0.club! }
            
            results[i].clubPerformances = shotsByClub.map { club, clubShots in
                WedgeClubPerformance(club: club, shots: clubShots)
            }.sorted { $0.club.order < $1.club.order }
            
            results[i].trends = WedgeBucketTrends(shots: bucketShots, trendPeriod: trendPeriod)
        }
        
        return results.filter { !$0.clubPerformances.isEmpty }
    }
}

struct WedgeClubPerformance: Identifiable {
    let id = UUID()
    let club: Club
    let shotCount: Int
    let dispersionDistance: Double
    let dispersionLateral: Double
    let avgLateral: Double
    let strokesGained: Double

    init(club: Club, shots: [Shot]) {
        self.club = club
        self.shotCount = shots.count
        
        let distances = shots.map { Double($0.result_distance) }
        self.dispersionDistance = calculateStandardDeviation(for: distances)
        
        let laterals = shots.map { Double($0.result_side) }
        self.dispersionLateral = calculateStandardDeviation(for: laterals)
        self.avgLateral = calculateAverage(for: laterals)
        self.strokesGained = calculateAverageStrokesGained(for: shots)
    }
}

struct WedgeBucketTrends {
    let distanceDispersionChange: Double
    let lateralDispersionChange: Double
    let avgLateralChange: Double
    let strokesGainedChange: Double
    
    static let zero = WedgeBucketTrends(distanceDispersionChange: 0, lateralDispersionChange: 0, avgLateralChange: 0, strokesGainedChange: 0)
    
    init(shots: [Shot], trendPeriod: Int) {
        let trendDate = Calendar.current.date(byAdding: .day, value: -trendPeriod, to: Date())!
        let previousTrendDate = Calendar.current.date(byAdding: .day, value: -(trendPeriod * 2), to: Date())!

        let recentShots = shots.filter { $0.created_on! > trendDate }
        let previousShots = shots.filter { $0.created_on! <= trendDate && $0.created_on! > previousTrendDate }
        
        let recentDistanceDispersion = calculateStandardDeviation(for: recentShots.map { Double($0.result_distance) })
        let previousDistanceDispersion = calculateStandardDeviation(for: previousShots.map { Double($0.result_distance) })
        
        if recentDistanceDispersion > 0 && previousDistanceDispersion > 0 {
            self.distanceDispersionChange = recentDistanceDispersion - previousDistanceDispersion
        } else {
            self.distanceDispersionChange = 0
        }
        
        let recentLateralDispersion = calculateStandardDeviation(for: recentShots.map { Double($0.result_side) })
        let previousLateralDispersion = calculateStandardDeviation(for: previousShots.map { Double($0.result_side) })

        if recentLateralDispersion > 0 && previousLateralDispersion > 0 {
            self.lateralDispersionChange = recentLateralDispersion - previousLateralDispersion
        } else {
            self.lateralDispersionChange = 0
        }
        
        let recentAvgLateral = calculateAverage(for: recentShots.map { Double($0.result_side) })
        let previousAvgLateral = calculateAverage(for: previousShots.map { Double($0.result_side) })
        
        if recentAvgLateral > 0 && previousAvgLateral > 0 {
            self.avgLateralChange = recentAvgLateral - previousAvgLateral
        } else {
            self.avgLateralChange = 0
        }
        
        let recentSG = calculateAverageStrokesGained(for: recentShots)
        let previousSG = calculateAverageStrokesGained(for: previousShots)
        
        if recentSG > 0 && previousSG > 0 {
            self.strokesGainedChange = recentSG - previousSG
        } else {
            self.strokesGainedChange = 0
        }
    }
    
    init(distanceDispersionChange: Double, lateralDispersionChange: Double, avgLateralChange: Double, strokesGainedChange: Double) {
        self.distanceDispersionChange = distanceDispersionChange
        self.lateralDispersionChange = lateralDispersionChange
        self.avgLateralChange = avgLateralChange
        self.strokesGainedChange = strokesGainedChange
    }
}

struct WedgeBucketView: View {
    let bucket: YardageBucket
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(bucket.name) (\(bucket.shotCount) shots)")
                .font(.title3).fontWeight(.semibold)
                .foregroundColor(.appPrimaryAccent)
            
            ForEach(bucket.clubPerformances) { performance in
                VStack(alignment: .leading) {
                    Text(performance.club.name ?? "Wedge")
                        .font(.headline)
                        .foregroundColor(.appPrimaryAccent)
                    
                    HStack {
                        Text("Avg Lateral Offset:")
                        Spacer()
                        Text(String(format: "%.1f yds %@", abs(performance.avgLateral), performance.avgLateral > 0 ? "R" : "L"))
                    }
                    .font(.subheadline)
                    .foregroundColor(.appRichAccent)
                    
                    HStack {
                        Text("Dispersion Distance:")
                        Spacer()
                        Text(String(format: "%.1f yds", performance.dispersionDistance))
                    }
                    .font(.subheadline)
                    .foregroundColor(.appRichAccent)
                    
                    HStack {
                        Text("Dispersion Lateral:")
                        Spacer()
                        Text(String(format: "%.1f yds", performance.dispersionLateral))
                    }
                    .font(.subheadline)
                    .foregroundColor(.appRichAccent)
                    
                    HStack {
                        Text("Strokes Gained:")
                        Spacer()
                        Text(String(format: "%.2f", performance.strokesGained))
                    }
                    .font(.subheadline)
                    .foregroundColor(.appRichAccent)
                }
                .padding(.leading)
            }
        }
    }
}

struct WedgeTrendsView: View {
    let buckets: [YardageBucket]
    let trendPeriod: Int
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading) {
                Text("Trends")
                    .font(.title3).fontWeight(.semibold)
                Text("(last \(trendPeriod) days vs. previous \(trendPeriod))")
                    .font(.caption)
            }
            .padding(.horizontal)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
            .background(Color.appPrimaryAccent)

            VStack(alignment: .leading, spacing: 16) {
                ForEach(buckets) { bucket in
                    VStack(alignment: .leading) {
                        Text(bucket.name)
                            .font(.headline)
                            .foregroundColor(.appPrimaryAccent)
                        
                        TrendView(metric: "Distance", change: bucket.trends.distanceDispersionChange, unit: "yds", positiveIsGood: false)
                        TrendView(metric: "Lateral", change: bucket.trends.lateralDispersionChange, unit: "yds", positiveIsGood: false)
                        TrendView(metric: "Avg Lateral", change: bucket.trends.avgLateralChange, unit: "yds", positiveIsGood: false)
                        TrendView(metric: "Strokes Gained", change: bucket.trends.strokesGainedChange, unit: "", positiveIsGood: true)
                    }
                }
            }
            .padding()
        }
    }
}

