//
//  ApproachPerformanceView.swift
//  gtrack
//
//  Created by Will Wagner on 10/26/25.
//

import SwiftUI
import CoreData

struct ApproachPerformanceView: View {
    let shots: [Shot]
    @Binding var isExpanded: Bool
    @AppStorage("trendTrackingPeriod") private var trendTrackingPeriod: Int = 14

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Club.order, ascending: true)],
        predicate: NSPredicate(format: "club_type IN {%d, %d, %d}", ClubType.wood, ClubType.iron, ClubType.wedge)
    )
    private var allApproachClubs: FetchedResults<Club>
    
    private var shotsByClub: [Club: [Shot]] {
        Dictionary(grouping: shots) { $0.club! }
    }
    
    private var clubPerformances: [ClubPerformance] {
        shotsByClub.compactMap { (club, shots) -> ClubPerformance? in
            guard !shots.isEmpty else { return nil }
            return ClubPerformance(club: club, shots: shots, trendPeriod: trendTrackingPeriod)
        }.sorted { $0.club.order < $1.club.order }
    }
    
    private var bestClubs: [ClubPerformance] {
        let sorted = clubPerformances.sorted { $0.strokesGained > $1.strokesGained }
        let count = max(1, Int((Double(sorted.count) * 0.25).rounded(.up)))
        return Array(sorted.prefix(count))
    }
    
    private var worstClubs: [ClubPerformance] {
        let sorted = clubPerformances.sorted { $0.strokesGained < $1.strokesGained }
        let count = max(1, Int((Double(sorted.count) * 0.25).rounded(.up)))
        return Array(sorted.prefix(count))
    }

    private var averageStrokesGained: Double {
        calculateAverageStrokesGained(for: shots)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 16) {
                Image("ApproachIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
                    .background(Color.white)
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Approach Performance")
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
                    VStack(spacing: 20) {
                        VStack {
                            Text("Best Clubs")
                                .font(.title3).fontWeight(.semibold)
                                .foregroundColor(.appPrimaryAccent)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            
                            ForEach(bestClubs, id: \.club.id) { performance in
                                ClubPerformanceRow(performance: performance)
                            }
                        }
                        
                        VStack {
                            Text("Worst Clubs")
                                .font(.title3).fontWeight(.semibold)
                                .foregroundColor(.appPrimaryAccent)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            ForEach(worstClubs, id: \.club.id) { performance in
                                ClubPerformanceRow(performance: performance)
                            }
                        }
                    }.padding([.horizontal, .top])
                    
                    trendsSection
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.appPrimaryAccent, lineWidth: 2)
        )
    }
    
    private var trendsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading) {
                Text("Trends")
                    .font(.title3).fontWeight(.semibold)
                Text("(last \(trendTrackingPeriod) days vs. previous \(trendTrackingPeriod))")
                    .font(.caption)
            }
            .padding(.horizontal)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
            .background(Color.appPrimaryAccent)

            VStack {
                ForEach(Array(allApproachClubs.enumerated()), id: \.element.id) { index, club in
                    if let performance = clubPerformances.first(where: { $0.club == club }) {
                        ClubTrendView(performance: performance)
                        
                        if let gapWarning = gapWarning(for: index) {
                            Text(gapWarning)
                                .font(.subheadline)
                                .foregroundColor(.appPrimaryAccent)
                                .padding(.vertical, 4)
                        }
                    }
                }
            }.padding()
        }
    }
    
    private func gapWarning(for index: Int) -> String? {
        let performanceByClubID = Dictionary(grouping: clubPerformances, by: { $0.club.objectID }).mapValues { $0.first! }

        guard index < allApproachClubs.count - 1 else { return nil }
        
        var nextClubWithPerformance: Club?
        for i in (index + 1)..<allApproachClubs.count {
            let club = allApproachClubs[i]
            if performanceByClubID[club.objectID] != nil {
                nextClubWithPerformance = club
                break
            }
        }
        
        guard let club1 = allApproachClubs[safe: index],
              let club2 = nextClubWithPerformance,
              let perf1 = performanceByClubID[club1.objectID],
              let perf2 = performanceByClubID[club2.objectID] else {
            return nil
        }

        let distance1 = perf1.avgDistance
        let distance2 = perf2.avgDistance
        
        guard distance1 > 0, distance2 > 0 else { return nil }
        
        let gap = abs(distance1 - distance2)
        
        if gap > 15 {
            return "⚠️ Gap too large: \(String(format: "%.0f", distance1)) yds - \(String(format: "%.0f", distance2)) yds"
        }
        
        return nil
    }
}

extension Collection {
    /// Returns the element at the specified index if it is within bounds, otherwise nil.
    subscript (safe index: Index) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}

struct ClubPerformanceRow: View {
    let performance: ClubPerformance
    
    var body: some View {
        VStack(alignment: .leading) {
            Text("\(performance.club.name ?? "Unknown Club") (\(performance.shotCount) shots)")
                .font(.headline)
                .foregroundColor(.appPrimaryAccent)
            
            HStack {
                VStack(alignment: .leading) {
                    Text("Avg Distance")
                    Text("Avg Miss")
                    Text("Dispersion")
                    Text("Strokes Gained")
                    Text("Well Struck")
                }
                .font(.subheadline)
                .foregroundColor(.appRichAccent)
                
                Spacer()
                
                VStack(alignment: .trailing) {
                    Text(String(format: "%.1f yds", performance.avgDistance))
                    Text(String(format: "%.1f yds %@", abs(performance.avgMiss), performance.avgMiss >= 0 ? "Right" : "Left"))
                    Text(String(format: "%.1f yds", performance.dispersion))
                    Text(String(format: "%.2f", performance.strokesGained))
                    Text(String(format: "%.1f%%", performance.wellStruckPercentage))
                }
                .font(.subheadline)
                .foregroundColor(.appPrimaryAccent)
            }
        }
        .padding(.vertical, 4)
    }
}

struct ClubTrendView: View {
    let performance: ClubPerformance
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(performance.club.name ?? "Club")
                .font(.headline)
                .foregroundColor(.appPrimaryAccent)
            TrendView(metric: "Distance", change: performance.trends.avgDistanceChange, unit: "yds", positiveIsGood: true)
            TrendView(metric: "Dispersion", change: performance.trends.dispersionChange, unit: "yds", positiveIsGood: false)
        }
        .padding(.vertical, 4)
    }
}
