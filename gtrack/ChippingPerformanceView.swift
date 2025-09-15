//
//  ChippingPerformanceView.swift
//  gtrack
//
//  Created by Will Wagner on 10/26/25.
//

import SwiftUI
import CoreData

struct ChippingPerformanceView: View {
    let shots: [Shot]
    @Binding var isExpanded: Bool
    @AppStorage("trendTrackingPeriod") private var trendTrackingPeriod: Int = 14
    
    private var performanceData: [LieTypeBucket] {
        LieTypeBucket.createBuckets(from: shots, trendPeriod: trendTrackingPeriod)
    }

    private var averageStrokesGained: Double {
        calculateAverageStrokesGained(for: shots)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 16) {
                Image("ChippingSessionIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
                    .background(Color.white)
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Chipping Performance")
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
                if performanceData.isEmpty {
                    ContentUnavailableView("No Chipping Shots", systemImage: "figure.golf", description: Text("Hit some chips to see your performance analysis here."))
                        .padding()
                } else {
                    VStack(spacing: 20) {
                        VStack(spacing: 20) {
                            ForEach(performanceData) { bucket in
                                LieTypeBucketView(bucket: bucket)
                            }
                        }
                        .padding([.horizontal, .top])
                        
                        ChippingTrendsView(buckets: performanceData, trendPeriod: trendTrackingPeriod)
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

struct LieTypeBucket: Identifiable {
    let id = UUID()
    let name: String
    var clubPerformances: [ChippingClubPerformance]
    var trends: ChippingBucketTrends
    
    var shotCount: Int {
        clubPerformances.reduce(0) { $0 + $1.shotCount }
    }
    
    static func createBuckets(from shots: [Shot], trendPeriod: Int) -> [LieTypeBucket] {
        let lieTypes: [Int16] = [LieType.fairway, LieType.rough, LieType.sand, LieType.deepRough, LieType.bare]
        var buckets = lieTypes.map { LieTypeBucket(name: LieTypeOptions.name(for: $0), clubPerformances: [], trends: .zero) }
        
        let shotsByLie = Dictionary(grouping: shots) { $0.lie_type }
        
        for i in 0..<buckets.count {
            guard let bucketShots = shotsByLie[lieTypes[i]] else { continue }
            
            let shotsByClub = Dictionary(grouping: bucketShots) { $0.club! }
            
            buckets[i].clubPerformances = shotsByClub.map { club, clubShots in
                ChippingClubPerformance(club: club, shots: clubShots)
            }.sorted { $0.club.order < $1.club.order }
            
            buckets[i].trends = ChippingBucketTrends(shots: bucketShots, trendPeriod: trendPeriod)
        }
        
        return buckets.filter { !$0.clubPerformances.isEmpty }
    }
}

struct ChippingClubPerformance: Identifiable {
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

struct ChippingBucketTrends {
    let distanceDispersionChange: Double
    let lateralDispersionChange: Double
    let avgLateralChange: Double
    let strokesGainedChange: Double
    
    static let zero = ChippingBucketTrends(distanceDispersionChange: 0, lateralDispersionChange: 0, avgLateralChange: 0, strokesGainedChange: 0)
    
    init(shots: [Shot], trendPeriod: Int) {
        let trendDate = Calendar.current.date(byAdding: .day, value: -trendPeriod, to: Date())!
        let previousTrendDate = Calendar.current.date(byAdding: .day, value: -(trendPeriod * 2), to: Date())!

        let recentShots = shots.filter { $0.created_on! > trendDate }
        let previousShots = shots.filter { $0.created_on! <= trendDate && $0.created_on! > previousTrendDate }
        
        self.distanceDispersionChange = (calculateStandardDeviation(for: recentShots.map { Double($0.result_distance) })) - (calculateStandardDeviation(for: previousShots.map { Double($0.result_distance) }))
        self.lateralDispersionChange = (calculateStandardDeviation(for: recentShots.map { Double($0.result_side) })) - (calculateStandardDeviation(for: previousShots.map { Double($0.result_side) }))
        self.avgLateralChange = (calculateAverage(for: recentShots.map { Double($0.result_side) })) - (calculateAverage(for: previousShots.map { Double($0.result_side) }))
        self.strokesGainedChange = (calculateAverageStrokesGained(for: recentShots)) - (calculateAverageStrokesGained(for: previousShots))
    }
    
    init(distanceDispersionChange: Double, lateralDispersionChange: Double, avgLateralChange: Double, strokesGainedChange: Double) {
        self.distanceDispersionChange = distanceDispersionChange
        self.lateralDispersionChange = lateralDispersionChange
        self.avgLateralChange = avgLateralChange
        self.strokesGainedChange = strokesGainedChange
    }
}

struct LieTypeBucketView: View {
    let bucket: LieTypeBucket
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(bucket.name.capitalized) (\(bucket.shotCount) shots)")
                .font(.title3).fontWeight(.semibold)
                .foregroundColor(.appPrimaryAccent)
            
            ForEach(bucket.clubPerformances) { performance in
                VStack(alignment: .leading) {
                    Text(performance.club.name ?? "Club")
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

struct ChippingTrendsView: View {
    let buckets: [LieTypeBucket]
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
                        Text(bucket.name.capitalized)
                            .font(.headline)
                            .foregroundColor(.appPrimaryAccent)
                        
                        TrendView(metric: "Distance Disp.", change: bucket.trends.distanceDispersionChange, unit: "yds", positiveIsGood: false)
                        TrendView(metric: "Lateral Disp.", change: bucket.trends.lateralDispersionChange, unit: "yds", positiveIsGood: false)
                        TrendView(metric: "Avg Lateral", change: bucket.trends.avgLateralChange, unit: "yds", positiveIsGood: false)
                        TrendView(metric: "Strokes Gained", change: bucket.trends.strokesGainedChange, unit: "", positiveIsGood: true)
                    }
                }
            }
            .padding()
        }
    }
}

