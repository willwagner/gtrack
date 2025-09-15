//
//  PuttingPerformanceView.swift
//  gtrack
//
//  Created by Will Wagner on 10/26/25.
//

import SwiftUI
import CoreData

struct PuttingPerformanceView: View {
    let shots: [Shot]
    @Binding var isExpanded: Bool
    @AppStorage("trendTrackingPeriod") private var trendTrackingPeriod: Int = 14
    @State private var showingLagRateInfo = false

    private var performanceData: [PuttingDistanceBucket] {
        PuttingDistanceBucket.createBuckets(from: shots, trendPeriod: trendTrackingPeriod)
    }

    private var averageStrokesGained: Double {
        calculateAverageStrokesGained(for: shots)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 16) {
                Image("PuttingSessionIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
                    .background(Color.white)
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Putting Performance")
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
                    ContentUnavailableView("No Putting Data", systemImage: "figure.golf", description: Text("Record some putts to see your performance analysis here."))
                        .padding()
                } else {
                    VStack(spacing: 20) {
                        VStack(spacing: 20) {
                            ForEach(performanceData) { bucket in
                                PuttingBucketView(bucket: bucket, showingLagRateInfo: $showingLagRateInfo)
                            }
                        }
                        .padding([.horizontal, .top])
                        
                        PuttingTrendsView(buckets: performanceData, trendPeriod: trendTrackingPeriod)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.appPrimaryAccent, lineWidth: 2)
        )
        .alert("Lag Rate", isPresented: $showingLagRateInfo) {
            Button("OK") { }
        } message: {
            Text("A 'lag putt' is any putt that finishes within 3 feet of the hole without being holed.")
        }
    }
}

struct PuttingDistanceBucket: Identifiable {
    let id = UUID()
    let name: String
    let shots: [Shot]
    let trends: PuttingTrends
    
    var makeRate: Double {
        let madePutts = shots.filter { $0.result_distance == 0 }.count
        return shots.isEmpty ? 0 : (Double(madePutts) / Double(shots.count)) * 100
    }
    
    var lagRate: Double {
        let missedPutts = shots.filter { $0.result_distance > 0 }
        guard !missedPutts.isEmpty else { return 0 }
        let laggedPutts = missedPutts.filter { $0.result_distance <= 36 }.count
        return (Double(laggedPutts) / Double(missedPutts.count)) * 100
    }
    
    var strokesGained: Double { calculateAverageStrokesGained(for: shots) }
    
    var percentShort: Double? {
        guard name == "10ft or less" else { return nil }
        let missedPutts = shots.filter { $0.result_distance > 0 }
        guard !missedPutts.isEmpty else { return 0 }
        let shortPutts = missedPutts.filter { $0.result_updown < 0 }.count
        return (Double(shortPutts) / Double(missedPutts.count)) * 100
    }
    
    var missTendency: String? {
        let missedPutts = shots.filter { $0.result_distance > 0 }
        guard missedPutts.count >= 10 else { return nil } // Minimum sample size

        let leftMisses = missedPutts.filter { $0.result_side < 0 }.count
        let rightMisses = missedPutts.filter { $0.result_side > 0 }.count
        
        let pValue = binomialTest(successes: leftMisses, trials: leftMisses + rightMisses)
        
        if pValue < 0.05 { // Significance level
            return leftMisses > rightMisses ? "Left" : "Right"
        }
        return nil
    }

    static func createBuckets(from shots: [Shot], trendPeriod: Int) -> [PuttingDistanceBucket] {
        let shortPutts = shots.filter { $0.target_distance <= 120 }
        let midPutts = shots.filter { $0.target_distance > 120 && $0.target_distance <= 360 }
        let longPutts = shots.filter { $0.target_distance > 360 }

        var buckets: [PuttingDistanceBucket] = []

        if !shortPutts.isEmpty {
            buckets.append(PuttingDistanceBucket(name: "10ft or less", shots: shortPutts, trendPeriod: trendPeriod))
        }
        if !midPutts.isEmpty {
            buckets.append(PuttingDistanceBucket(name: "10-30ft", shots: midPutts, trendPeriod: trendPeriod))
        }
        if !longPutts.isEmpty {
            buckets.append(PuttingDistanceBucket(name: "30ft and over", shots: longPutts, trendPeriod: trendPeriod))
        }

        return buckets
    }
    
    init(name: String, shots: [Shot], trendPeriod: Int) {
        self.name = name
        self.shots = shots
        self.trends = PuttingTrends(shots: shots, trendPeriod: trendPeriod, isShortPutts: name == "10ft or less")
    }
}

struct PuttingTrends {
    let makeRateChange: Double
    let lagRateChange: Double
    let strokesGainedChange: Double
    let percentShortChange: Double?
    
    init(shots: [Shot], trendPeriod: Int, isShortPutts: Bool) {
        let trendDate = Calendar.current.date(byAdding: .day, value: -trendPeriod, to: Date())!
        let previousTrendDate = Calendar.current.date(byAdding: .day, value: -(trendPeriod * 2), to: Date())!

        let recentShots = shots.filter { $0.created_on! > trendDate }
        let previousShots = shots.filter { $0.created_on! <= trendDate && $0.created_on! > previousTrendDate }

        let recentMakeRate = recentShots.isEmpty ? 0 : Double(recentShots.filter { $0.result_distance == 0 }.count) / Double(recentShots.count) * 100
        let previousMakeRate = previousShots.isEmpty ? 0 : Double(previousShots.filter { $0.result_distance == 0 }.count) / Double(previousShots.count) * 100
        self.makeRateChange = recentMakeRate - previousMakeRate

        let recentMissed = recentShots.filter { $0.result_distance > 0 }
        let recentLagged = recentMissed.filter { $0.result_distance <= 36 }.count
        let recentLagRate = recentMissed.isEmpty ? 0 : Double(recentLagged) / Double(recentMissed.count) * 100
        
        let previousMissed = previousShots.filter { $0.result_distance > 0 }
        let previousLagged = previousMissed.filter { $0.result_distance <= 36 }.count
        let previousLagRate = previousMissed.isEmpty ? 0 : Double(previousLagged) / Double(previousMissed.count) * 100
        self.lagRateChange = (recentLagRate - previousLagRate).isNaN ? 0 : recentLagRate - previousLagRate

        self.strokesGainedChange = calculateAverageStrokesGained(for: recentShots) - calculateAverageStrokesGained(for: previousShots)

        if isShortPutts {
            let recentMissed = recentShots.filter { $0.result_distance > 0 }
            let recentShort = recentMissed.filter { $0.result_updown < 0 }.count
            let recentPercentShort = recentMissed.isEmpty ? 0 : Double(recentShort) / Double(recentMissed.count) * 100

            let previousMissed = previousShots.filter { $0.result_distance > 0 }
            let previousShort = previousMissed.filter { $0.result_updown < 0 }.count
            let previousPercentShort = previousMissed.isEmpty ? 0 : Double(previousShort) / Double(previousMissed.count) * 100
            
            self.percentShortChange = (recentPercentShort - previousPercentShort).isNaN ? 0 : (recentPercentShort - previousPercentShort)
        } else {
            self.percentShortChange = nil
        }
    }
}

struct PuttingBucketView: View {
    let bucket: PuttingDistanceBucket
    @Binding var showingLagRateInfo: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(bucket.name) (\(bucket.shots.count) shots)")
                .font(.title3).fontWeight(.semibold)
                .foregroundColor(.appPrimaryAccent)
            
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Make Rate:")
                    Spacer()
                    Text(String(format: "%.1f%%", bucket.makeRate))
                }
                HStack {
                    HStack(spacing: 4) {
                        Text("Lag Rate:")
                        Button(action: { showingLagRateInfo = true }) { Image(systemName: "info.circle") }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                    Text(String(format: "%.1f%%", bucket.lagRate))
                }
                if let percentShort = bucket.percentShort {
                    HStack {
                        Text("% Short of Hole:")
                        Spacer()
                        Text(String(format: "%.1f%%", percentShort))
                    }
                }
                HStack {
                    Text("Strokes Gained:")
                    Spacer()
                    Text(String(format: "%.2f", bucket.strokesGained))
                }
                if let tendency = bucket.missTendency {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                        Text("More putts miss to the ") + Text(tendency).bold()
                    }
                }
            }
            .font(.subheadline)
            .foregroundColor(.appRichAccent)
            .padding(.leading)
        }
    }
}

struct PuttingTrendsView: View {
    let buckets: [PuttingDistanceBucket]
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
                        
                        TrendView(metric: "Make Rate", change: bucket.trends.makeRateChange, unit: "%", positiveIsGood: true)
                        TrendView(metric: "Lag Rate", change: bucket.trends.lagRateChange, unit: "%", positiveIsGood: true)
                        if let shortChange = bucket.trends.percentShortChange {
                            TrendView(metric: "% Short", change: shortChange, unit: "%", positiveIsGood: false)
                        }
                        TrendView(metric: "Strokes Gained", change: bucket.trends.strokesGainedChange, unit: "", positiveIsGood: true)
                    }
                }
            }
            .padding()
        }
    }
}

