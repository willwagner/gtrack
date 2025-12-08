//
//  ChartViewModel.swift
//  gtrack
//
//  Created by Will Wagner on 7/9/25.
//

import SwiftUI
import CoreData
import Combine

class ChartViewModel: ObservableObject {
    @Published var chartName: String
    @Published var useAdjustedDistance: Bool = false
    @Published var legendItems: [SeriesLegendInfo] = []
    @Published var plotPointsBySeries: [String: [PlottablePoint]] = [:]
    
    var plotPoints: [PlottablePoint] {
        return legendItems.flatMap { plotPointsBySeries[$0.id] ?? [] }
    }

    private var seriesVisibility: [String: Bool] = [:]
    private var allShots: [Shot]
    private var filters: [ChartBuilderItem]
    private var series: [ChartBuilderItem]
    private var filterLogic: FilterLogic
    private var savedChart: SavedChart?
    private var context: NSManagedObjectContext?
    private var cancellables = Set<AnyCancellable>()
    
    let chartType: ChartType

    init(allShots: [Shot], filters: [ChartBuilderItem], series: [ChartSeriesItem], filterLogic: FilterLogic, chartType: ChartType) {
        self.allShots = allShots
        self.filters = filters
        
        if series.isEmpty {
            let clubNames = Set(allShots.compactMap { $0.club?.name })
            var clubs: [Club] = []
            if let context = allShots.first?.managedObjectContext {
                let request: NSFetchRequest<Club> = Club.fetchRequest()
                if var fetchedClubs = try? context.fetch(request) {
                    fetchedClubs = fetchedClubs.filter { clubNames.contains($0.name ?? "") }
                    fetchedClubs.sort { clubA, clubB in
                        if clubA.club_type != clubB.club_type { return clubA.club_type < clubB.club_type }
                        if !clubA.is_custom && clubB.is_custom { return true }
                        if clubA.is_custom && !clubB.is_custom { return false }
                        if !clubA.is_custom && !clubB.is_custom { return clubA.order < clubB.order }
                        return (clubA.name ?? "") < (clubB.name ?? "")
                    }
                    clubs = fetchedClubs
                }
            }
            self.series = clubs.map { ChartBuilderItem(field: .builtIn(.club), value: .string($0.name ?? ""), chartType: chartType) }
        } else {
            self.series = series.flatMap { seriesItem -> [ChartBuilderItem] in
                switch seriesItem.values {
                case .strings(let values):
                    return values.map { ChartBuilderItem(field: seriesItem.field, value: .string($0), chartType: seriesItem.chartType) }
                case .ranges(let ranges):
                    return ranges.map { ChartBuilderItem(field: seriesItem.field, value: .range($0.lowerBound, $0.upperBound), chartType: seriesItem.chartType) }
                case .dateRanges(let dateRanges):
                    return dateRanges.map { ChartBuilderItem(field: seriesItem.field, value: .dateRange($0.start, $0.end), chartType: seriesItem.chartType) }
                case .pointRanges(let pointRanges):
                    return pointRanges.map { ChartBuilderItem(field: seriesItem.field, value: .pointRange($0), chartType: seriesItem.chartType) }
                }
            }
        }
        
        self.filterLogic = filterLogic
        self.chartType = chartType
        self.chartName = "Untitled Chart"
        
        setupSubscribers()
        calculateAllStatistics()
        updatePlottablePoints()
    }
    
    init(allShots: [Shot], savedChart: SavedChart, context: NSManagedObjectContext) {
        self.allShots = allShots
        
        let loader = ChartLoader(context: context)
        let rehydratedData = loader.rehydrate(savedChart: savedChart)
        
        self.filters = rehydratedData.filters
        if rehydratedData.series.isEmpty {
            let clubNames = Set(allShots.compactMap { $0.club?.name })
            var clubs: [Club] = []
            let request: NSFetchRequest<Club> = Club.fetchRequest()
            if var fetchedClubs = try? context.fetch(request) {
                fetchedClubs = fetchedClubs.filter { clubNames.contains($0.name ?? "") }
                fetchedClubs.sort { clubA, clubB in
                    if clubA.club_type != clubB.club_type { return clubA.club_type < clubB.club_type }
                    if !clubA.is_custom && clubB.is_custom { return true }
                    if clubA.is_custom && !clubB.is_custom { return false }
                    if !clubA.is_custom && !clubB.is_custom { return clubA.order < clubB.order }
                    return (clubA.name ?? "") < (clubB.name ?? "")
                }
                clubs = fetchedClubs
            }
            self.series = clubs.map { ChartBuilderItem(field: .builtIn(.club), value: .string($0.name ?? ""), chartType: ChartTypeValue.toChartType(savedChart.chartType)) }
        } else {
            self.series = rehydratedData.series.flatMap { seriesItem -> [ChartBuilderItem] in
                switch seriesItem.values {
                case .strings(let values):
                    return values.map { ChartBuilderItem(field: seriesItem.field, value: .string($0), chartType: seriesItem.chartType) }
                case .ranges(let ranges):
                    return ranges.map { ChartBuilderItem(field: seriesItem.field, value: .range($0.lowerBound, $0.upperBound), chartType: seriesItem.chartType) }
                case .dateRanges(let dateRanges):
                    return dateRanges.map { ChartBuilderItem(field: seriesItem.field, value: .dateRange($0.start, $0.end), chartType: seriesItem.chartType) }
                case .pointRanges(let pointRanges):
                    return pointRanges.map { ChartBuilderItem(field: seriesItem.field, value: .pointRange($0), chartType: seriesItem.chartType) }
                }
            }
        }
        
        self.filterLogic = rehydratedData.filterLogic
        self.chartType = ChartTypeValue.toChartType(savedChart.chartType)
        self.chartName = rehydratedData.name
        self.savedChart = savedChart
        self.context = context
        
        setupSubscribers()
        calculateAllStatistics()
        updatePlottablePoints()
    }
    
    private func setupSubscribers() {
        $useAdjustedDistance
            .sink { [weak self] _ in
                self?.updatePlottablePoints()
            }
            .store(in: &cancellables)
    }
    
    var yAxisRange: ClosedRange<Double> {
        let allDistances = plotPoints.map { $0.distance }
        let buffer = 10.0
        
        guard let minDistance = allDistances.min(), let maxDistance = allDistances.max() else {
            return 0...100
        }
        
        return (minDistance - buffer)...(maxDistance + buffer)
    }
    
    func getSavedChart() -> SavedChart? {
        return savedChart
    }
    
    func getFilters() -> [ChartBuilderItem] {
        return filters
    }
    
    func getSeries() -> [ChartBuilderItem] {
        return series
    }
    
    func getFilterLogic() -> FilterLogic {
        return filterLogic
    }

    func setChartName(_ name: String) {
        chartName = name
    }
    
    private func calculateAllStatistics() {
        // Create a lookup dictionary for club sorting info
        struct ClubSortInfo { let type: Int16; let order: Int; let isCustom: Bool }
        let clubInfo: [String: ClubSortInfo] = {
            var infoDict: [String: ClubSortInfo] = [:]
            if let context = allShots.first?.managedObjectContext {
                let request: NSFetchRequest<Club> = Club.fetchRequest()
                if let clubs = try? context.fetch(request) {
                    for club in clubs {
                        infoDict[club.name ?? ""] = ClubSortInfo(type: club.club_type, order: Int(club.order), isCustom: club.is_custom)
                    }
                }
            }
            return infoDict
        }()

        let sortedSeries = series.sorted { seriesA, seriesB in
            guard case .builtIn(let fieldA) = seriesA.field, fieldA == .club,
                  case .builtIn(let fieldB) = seriesB.field, fieldB == .club,
                  case .string(let clubNameA) = seriesA.value,
                  case .string(let clubNameB) = seriesB.value,
                  let infoA = clubInfo[clubNameA], let infoB = clubInfo[clubNameB] else {
                return false // Default order if not sorting by club
            }

            if infoA.type != infoB.type { return infoA.type < infoB.type }
            if !infoA.isCustom && infoB.isCustom { return true }
            if infoA.isCustom && !infoB.isCustom { return false }
            if !infoA.isCustom && !infoB.isCustom { return infoA.order < infoB.order }
            return clubNameA < clubNameB // Both are custom
        }

        legendItems = sortedSeries.enumerated().map { index, seriesItem in
            // Get all shots for this series, including mis-hits
            let allSeriesShots = filterShots(for: seriesItem, includeMishits: true)
            
            // Get only the well-struck shots for dispersion and other stats
            let wellStruckShots = allSeriesShots.filter { $0.outcome != ShotOutcome.mishit }
            
            let stats = calculateStatistics(for: wellStruckShots, totalShots: allSeriesShots.count)
            let color = Color.chartColors[index % Color.chartColors.count]
            
            let id = seriesItem.id.uuidString
            seriesVisibility[id] = true
            
            return SeriesLegendInfo(
                id: id,
                name: seriesItem.description,
                stats: stats,
                color: color,
                isVisible: true
            )
        }
    }
    
    private func updatePlottablePoints() {
        plotPointsBySeries.removeAll()

        for seriesItem in series {
            let seriesId = seriesItem.id.uuidString
            guard seriesVisibility[seriesId] ?? true else { continue }

            // Plottable points should only be well-struck shots
            let wellStruckShots = filterShots(for: seriesItem, includeMishits: false)

            // Find the corresponding legend item to get the correct color
            guard let legendItem = legendItems.first(where: { $0.id == seriesId }) else { continue }
            let color = legendItem.color

            plotPointsBySeries[seriesId] = wellStruckShots.map { shot in
                let lateral = Double(shot.result_side)
                let distance: Double
                switch chartType {
                case .fullShot:
                    distance = useAdjustedDistance ? Double(shot.adjustedDistance) : Double(shot.result_distance)
                case .putting, .chipping, .wedge:
                    distance = Double(shot.result_updown)
                }
                return PlottablePoint(distance: distance, lateral: lateral, seriesName: seriesItem.description, color: color)
            }
        }
    }
    
    private func filterShots(for series: ChartBuilderItem, includeMishits: Bool) -> [Shot] {
        let baseShots = includeMishits ? allShots : allShots.filter { $0.outcome != ShotOutcome.mishit }
        
        let seriesShots = baseShots.filter { match(shot: $0, with: series) }
        
        if filters.isEmpty {
            return seriesShots
        }
        
        switch filterLogic {
        case .and:
            return seriesShots.filter { shot in
                filters.allSatisfy { filter in
                    match(shot: shot, with: filter)
                }
            }
        case .or:
            return seriesShots.filter { shot in
                filters.contains { filter in
                    match(shot: shot, with: filter)
                }
            }
        }
    }
    
    private func getClub(by name: String) -> Club? {
        if let context = self.context {
            let request: NSFetchRequest<Club> = Club.fetchRequest()
            request.predicate = NSPredicate(format: "name == %@", name)
            request.fetchLimit = 1
            if let clubs = try? context.fetch(request) {
                return clubs.first
            }
        }
        return nil
    }

    private func calculateStatistics(for shots: [Shot], totalShots: Int) -> SeriesStatistics {
        let stats = Shot.calculateStats(for: shots, chartType: chartType)
        let wellStruckPercentage = totalShots > 0 ? (Double(shots.count) / Double(totalShots)) * 100 : 0
        
        let totalSG = shots.reduce(0) { sum, shot in
            sum + StrokesGainedCalculator.shared.calculateSG(shot: shot)
        }
        let avgSG = shots.isEmpty ? 0 : totalSG / Double(shots.count)

        if chartType == .putting {
            let madeCount = shots.filter { $0.result_distance == 0 }.count
            let percentageMade = shots.isEmpty ? 0 : (Double(madeCount) / Double(shots.count)) * 100
            
            return SeriesStatistics(
                avgDistance: stats.avgDistance,
                avgLateral: stats.avgLateral,
                lateralDispersionWidth: stats.lateralDispersionWidth,
                verticalDispersionHeight: stats.verticalDispersionHeight,
                coreShotCount: stats.coreShotCount,
                minLat: stats.minLat,
                maxLat: stats.maxLat,
                minDist: stats.minDist,
                maxDist: stats.maxDist,
                percentageMade: percentageMade,
                puttCount: totalShots, // Total shots for this series
                wellStruckPercentage: 100, // N/A for putting
                averageSG: avgSG
            )
        } else {
            return SeriesStatistics(
                avgDistance: stats.avgDistance,
                avgLateral: stats.avgLateral,
                lateralDispersionWidth: stats.lateralDispersionWidth,
                verticalDispersionHeight: stats.verticalDispersionHeight,
                coreShotCount: stats.coreShotCount,
                minLat: stats.minLat,
                maxLat: stats.maxLat,
                minDist: stats.minDist,
                maxDist: stats.maxDist,
                percentageMade: 0,
                puttCount: totalShots, // Total shots for this series
                wellStruckPercentage: wellStruckPercentage,
                averageSG: avgSG
            )
        }
    }
    
    func setSeriesVisibility(for seriesId: String, to isVisible: Bool) {
        seriesVisibility[seriesId] = isVisible

        if let index = legendItems.firstIndex(where: { $0.id == seriesId }) {
            let oldItem = legendItems[index]
            let newItem = SeriesLegendInfo(
                id: oldItem.id,
                name: oldItem.name,
                stats: oldItem.stats,
                color: oldItem.color,
                isVisible: isVisible
            )
            legendItems[index] = newItem
        }
        
        updatePlottablePoints()
    }

    // MARK - Helper Methods
    
    private func match(shot: Shot, with filter: ChartBuilderItem) -> Bool {
        switch filter.field {
        case .builtIn(.distance):
            let shotValue = shot.result_distance
            if case let .range(min, max) = filter.value {
                return Double(shotValue) >= min && Double(shotValue) <= max
            }
        case .builtIn(.lateral):
            let shotValue = shot.result_side
            if case let .range(min, max) = filter.value {
                return Double(shotValue) >= min && Double(shotValue) <= max
            }
        default:
            break
        }
        
        switch filter.value {
        case .string(let value):
            guard !value.isEmpty else { return true }
            return stringValue(for: filter.field, in: shot).localizedCaseInsensitiveContains(value)
        case .range(let min, let max):
            let shotValue = Double(stringValue(for: filter.field, in: shot)) ?? 0
            return shotValue >= min && shotValue <= max
        case .dateRange(let start, let end):
            guard let shotDate = shot.created_on else { return false }
            return shotDate >= start && shotDate <= end
        case .pointRange(let range):
            let (shotX, shotY) = pointValue(for: filter.field, in: shot)
            return shotX >= range.xMin && shotX <= range.xMax && shotY >= range.yMin && shotY <= range.yMax
        }
    }

    private func pointValue(for field: ChartField, in shot: Shot) -> (Double, Double) {
        switch field {
        case .builtIn(let builtInField):
            switch builtInField {
            case .lie:
                return (Double(shot.lie_side), Double(shot.lie_updown))
            default:
                return (0, 0)
            }
        case .custom:
            return (0, 0)
        }
    }

    private func stringValue(for field: ChartField, in shot: Shot) -> String {
        switch field {
        case .builtIn(let builtInField):
            switch builtInField {
            case .chipDistanceToGreen: return String(shot.chip_distance_to_green)
            case .chipDistanceGreenToHole: return String(shot.chip_distance_green_to_hole)
            case .club: return shot.club?.name ?? ""
            case .course: return shot.game?.course?.name ?? ""
            case .date: return shot.created_on?.formatted(date: .abbreviated, time: .omitted) ?? ""
            case .roundType: return shot.game?.category ?? ""
            case .weather: return String(shot.game?.weather ?? 0)
            case .windSpeed: return String(shot.game?.wind_speed ?? 0)
            case .temperature: return String(shot.game?.temperature ?? 0)
            case .puttBreak: return String(shot.putt_break)
            case .puttSlope: return String(shot.putt_slope)
            case .hole: return String(shot.hole)
            case .lieType: return String(shot.lie_type)
            case .lie: return "(\(shot.lie_side), \(shot.lie_updown))"
            case .commitmentLevel: return String(shot.mental_commit)
            case .focusLevel: return String(shot.mental_focus)
            case .planning: return "" // Not a direct string value
            case .elevation: return "" // Not a direct string value
            case .windDirection: return "" // Not a direct string value
            case .faceLocation: return "" // Not a direct string value
            case .strike: return "" // Not a direct string value
            case .shape: return "" // Not a direct string value
            case .lateral: return String(shot.result_side)
            case .distance: return String(shot.result_distance)
            case .adjustedDistance: return String(shot.adjustedDistance)
            }
        case .custom(let attribute):
            let request: NSFetchRequest<ShotAttributeValue> = ShotAttributeValue.fetchRequest()
            request.predicate = NSPredicate(format: "shot == %@ AND attribute == %@", shot, attribute)
            do {
                let values = try shot.managedObjectContext?.fetch(request)
                if let value = values?.first {
                    if attribute.type == CustomAttributeType.picker {
                        return value.option_value?.name ?? ""
                    } else {
                        return String(value.numeric_value)
                    }
                }
            } catch {
                print("Error fetching attribute value: \(error)")
            }
                return ""
        }
    }
    
}
