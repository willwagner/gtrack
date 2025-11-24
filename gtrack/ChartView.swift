//
//  ChartView.swift
//  gtrack
//
//  Created by Will Wagner on 7/9/25.
//

import SwiftUI
import Charts
import Combine
import CoreData

struct ChartView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @StateObject var viewModel: ChartViewModel
    
    private var chartType: ChartType {
        return viewModel.chartType
    }
    
    @State private var showingSaveAlert = false
    @State private var newChartName: String = ""

    var body: some View {
        VStack {
            scatterPlot
            if viewModel.chartType != .putting {
                chartControls
            }
            statisticsLegend
        }
        .navigationTitle(viewModel.chartType == .putting ? "Putting Chart" : viewModel.chartName)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Save") {
                    newChartName = viewModel.chartName
                    showingSaveAlert = true
                }
            }
        }
        .alert("Save Chart", isPresented: $showingSaveAlert) {
            TextField("Chart Name", text: $newChartName)
            Button("Save") {
                viewModel.setChartName(newChartName)
                saveChart()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Please enter a name for your chart.")
        }
    }
    
    private func saveChart() {
        let manager = ChartDataManager(context: viewContext)
        
        if let savedChart = viewModel.getSavedChart() {
            manager.updateChartName(for: savedChart, with: viewModel.chartName)
        } else {
            do {
                let seriesGroupedByField = Dictionary(grouping: viewModel.getSeries(), by: { $0.field })
                
                let seriesItems = seriesGroupedByField.map { (field, builderItems) -> ChartSeriesItem in
                    let values: SeriesValue
                    
                    // Assuming all items in a group have the same type of value (string, range, etc.)
                    let firstValue = builderItems.first!.value
                    
                    switch firstValue {
                    case .string:
                        let allStrings = builderItems.compactMap { item -> String? in
                            if case .string(let s) = item.value { return s }
                            return nil
                        }
                        values = .strings(Set(allStrings))
                        
                    case .range:
                        let allRanges = builderItems.compactMap { item -> CodableRange? in
                            if case .range(let min, let max) = item.value {
                                return CodableRange(from: min...max)
                            }
                            return nil
                        }
                        values = .ranges(allRanges)
                        
                    case .dateRange:
                        let allDateRanges = builderItems.compactMap { item -> DateInterval? in
                            if case .dateRange(let start, let end) = item.value {
                                return DateInterval(start: start, end: end)
                            }
                            return nil
                        }
                        values = .dateRanges(allDateRanges)
                        
                    case .pointRange:
                        let allPointRanges = builderItems.compactMap { item -> CodablePointRange? in
                            if case .pointRange(let pr) = item.value { return pr }
                            return nil
                        }
                        values = .pointRanges(allPointRanges)
                    }
                    
                    return ChartSeriesItem(field: field, values: values, chartType: viewModel.chartType)
                }
                
                try manager.saveChart(
                    name: viewModel.chartName,
                    filters: viewModel.getFilters(),
                    series: seriesItems,
                    filterLogic: viewModel.getFilterLogic(),
                    chartType: viewModel.chartType
                )
            } catch {
                print("Failed to save chart: \(error)")
            }
        }
    }
    
    @ViewBuilder
    private var scatterPlot: some View {
        Chart {
            ForEach(viewModel.legendItems) { series in
                if series.isVisible {
                    // Draw the dispersion oval for the series
                    dispersionOval(for: series)
                    
                    // Draw the points for the series
                    if let points = viewModel.plotPointsBySeries[series.id] {
                        ForEach(points) { point in
                            shotPoint(for: point)
                        }
                    }
                }
            }
        }
        .chartLegend(.hidden)
        .chartXAxis { chartXAxis }
        .chartYAxis { chartYAxis }
        .chartXAxisLabel(chartXAxisLabel)
        .chartYAxisLabel(chartYAxisLabel)
        .chartYScale(domain: chartYScaleDomain)
        .chartXScale(domain: chartXScaleDomain)
        .if(viewModel.chartType == .fullShot) { view in
            view.aspectRatio(1, contentMode: .fit)
        }
        .frame(height: 300)
        .padding()
        .animation(.default, value: viewModel.plotPoints.count)
    }

    @ChartContentBuilder
    private func dispersionOval(for series: SeriesLegendInfo) -> some ChartContent {
        let isPuttingChart = viewModel.chartType == .putting
        let conversionFactor = isPuttingChart ? 12.0 : 1.0

        let centerX = series.stats.avgLateral
        let centerY = series.stats.avgDistance
        let width = series.stats.lateralDispersionWidth / conversionFactor
        let height = series.stats.verticalDispersionHeight / conversionFactor
        
        RectangleMark(
            xStart: .value("xStart", centerX - width / 2),
            xEnd: .value("xEnd", centerX + width / 2),
            yStart: .value("yStart", centerY - height / 2),
            yEnd: .value("yEnd", centerY + height / 2)
        )
        .foregroundStyle(.clear)
        .annotation(position: .overlay) {
            Ellipse().strokeBorder(series.color, lineWidth: 2)
        }
    }

    @ChartContentBuilder
    private func shotPoint(for point: PlottablePoint) -> some ChartContent {
        PointMark(
            x: .value(pointXAxisLabel, point.lateral),
            y: .value(pointYAxisLabel, point.distance)
        )
        .foregroundStyle(point.color)
    }
    
    @ViewBuilder
    private var chartControls: some View {
        if viewModel.chartType != .putting && viewModel.chartType != .chipping && viewModel.chartType != .wedge {
            HStack(spacing: 0) {
                Button(action: { viewModel.useAdjustedDistance = false }) {
                    Text("Actual")
                        .padding(.vertical, 8)
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity)
                }
                .background(viewModel.useAdjustedDistance ? Color(.secondarySystemBackground) : Color.accentColor)
                .foregroundColor(viewModel.useAdjustedDistance ? .primary : .white)

                Button(action: { viewModel.useAdjustedDistance = true }) {
                    Text("Adjusted")
                        .padding(.vertical, 8)
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity)
                }
                .background(viewModel.useAdjustedDistance ? Color.accentColor : Color(.secondarySystemBackground))
                .foregroundColor(viewModel.useAdjustedDistance ? .white : .primary)
            }
            .clipShape(Capsule())
            .padding()
        }
    }
    
    @ViewBuilder
    private var statisticsLegend: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(viewModel.legendItems) { item in
                    seriesLegendRow(item: item)
                }
            }
            .padding()
        }
    }
    
    @ViewBuilder
    private func seriesLegendRow(item: SeriesLegendInfo) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Rectangle()
                .fill(item.color)
                .frame(width: 20, height: 20)
                .padding(.top, 4)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(item.name).font(.headline)
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { item.isVisible },
                        set: { viewModel.setSeriesVisibility(for: item.id, to: $0) }
                    ).animation())
                }
                
                if viewModel.chartType != .putting {
                    let wellStruckText = String(format: "%.0f%%", item.stats.wellStruckPercentage)
                    Text("(\(item.stats.puttCount) shots, \(wellStruckText) Well Struck)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                if viewModel.chartType == .putting {
                    puttingStatsView(for: item)
                } else if viewModel.chartType == .chipping {
                    chippingStatsView(for: item)
                } else if viewModel.chartType == .wedge {
                    wedgeStatsView(for: item)
                } else {
                    fullShotStatsView(for: item)
                }
            }
        }
        .padding(.vertical, 4)
        .opacity(item.isVisible ? 1.0 : 0.5)
    }

    @ViewBuilder
    private func fullShotStatsView(for item: SeriesLegendInfo) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Calculated Distance: \(item.stats.avgDistance, specifier: "%.0f") yds")
                .font(.subheadline)
            Text("Calculated Offset: \(abs(item.stats.avgLateral), specifier: "%.1f") yds \(item.stats.avgLateral < 0 ? "Left" : "Right")")
                .font(.subheadline)
            Text("Dispersion: \(item.stats.lateralDispersionWidth, specifier: "%.1f") yds x \(item.stats.verticalDispersionHeight, specifier: "%.1f") yds")
                .font(.subheadline)
            Text("Average SG: \(item.stats.averageSG, specifier: "%.2f")")
                .font(.subheadline)
        }
    }
    
    @ViewBuilder
    private func puttingStatsView(for item: SeriesLegendInfo) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 16) {
                VStack(alignment: .leading) {
                    Text("Made %").bold()
                    Text("\(String(format: "%.1f", item.stats.percentageMade))%")
                }
                VStack(alignment: .leading) {
                    Text("Left/Right").bold()
                    Text("\(String(format: "%.1f", abs(item.stats.avgLateral)))in \(item.stats.avgLateral > 0 ? "Right" : "Left")")
                }
                VStack(alignment: .leading) {
                    Text("Short/Long").bold()
                    Text("\(String(format: "%.1f", abs(item.stats.avgDistance)))in \(item.stats.avgDistance > 0 ? "Long" : "Short")")
                }
                VStack(alignment: .leading) {
                    Text("Putt Count").bold()
                    Text("\(item.stats.puttCount)")
                }
            }
            .font(.caption)
            Text("Average SG: \(item.stats.averageSG, specifier: "%.2f")")
                .font(.caption)
                .bold()
        }
    }
    
    @ViewBuilder
    private func chippingStatsView(for item: SeriesLegendInfo) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 16) {
                VStack(alignment: .leading) {
                    Text("Made %").bold()
                    Text("\(String(format: "%.1f", item.stats.percentageMade))%")
                }
                VStack(alignment: .leading) {
                    Text("Left/Right").bold()
                    Text("\(String(format: "%.1f", abs(item.stats.avgLateral)))ft \(item.stats.avgLateral > 0 ? "Right" : "Left")")
                }
                VStack(alignment: .leading) {
                    Text("Short/Long").bold()
                    Text("\(String(format: "%.1f", abs(item.stats.avgDistance)))ft \(item.stats.avgDistance > 0 ? "Long" : "Short")")
                }
                VStack(alignment: .leading) {
                    Text("Wedge Count").bold()
                    Text("\(item.stats.puttCount)")
                }
            }
            .font(.caption)
            Text("Average SG: \(item.stats.averageSG, specifier: "%.2f")")
                .font(.caption)
                .bold()
        }
    }
    
    @ViewBuilder
    private func wedgeStatsView(for item: SeriesLegendInfo) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 16) {
                VStack(alignment: .leading) {
                    Text("Made %").bold()
                    Text("\(String(format: "%.1f", item.stats.percentageMade))%")
                }
                VStack(alignment: .leading) {
                    Text("Left/Right").bold()
                    Text("\(String(format: "%.1f", abs(item.stats.avgLateral)))ft \(item.stats.avgLateral > 0 ? "Right" : "Left")")
                }
                VStack(alignment: .leading) {
                    Text("Short/Long").bold()
                    Text("\(String(format: "%.1f", abs(item.stats.avgDistance)))ft \(item.stats.avgDistance > 0 ? "Long" : "Short")")
                }
                VStack(alignment: .leading) {
                    Text("Wedge Count").bold()
                    Text("\(item.stats.puttCount)")
                }
            }
            .font(.caption)
            Text("Average SG: \(item.stats.averageSG, specifier: "%.2f")")
                .font(.caption)
                .bold()
        }
    }

    // MARK: - Axis Computed Properties
    
    private var fullShotScaleDomains: (x: ClosedRange<Double>, y: ClosedRange<Double>) {
        let allPoints = viewModel.plotPoints
        let legendItems = viewModel.legendItems.filter { $0.isVisible }
        
        guard !allPoints.isEmpty || !legendItems.isEmpty else {
            return (x: -50...50, y: 0...100)
        }

        // Calculate min/max from individual points
        let allXPoints = allPoints.map { $0.lateral }
        let allYPoints = allPoints.map { $0.distance }
        
        var minX = allXPoints.min() ?? 0
        var maxX = allXPoints.max() ?? 0
        var minY = allYPoints.min() ?? 0
        var maxY = allYPoints.max() ?? 0

        // Expand min/max to include dispersion ovals
        for item in legendItems {
            let stats = item.stats
            let ovalMinX = stats.avgLateral - (stats.lateralDispersionWidth / 2)
            let ovalMaxX = stats.avgLateral + (stats.lateralDispersionWidth / 2)
            let ovalMinY = stats.avgDistance - (stats.verticalDispersionHeight / 2)
            let ovalMaxY = stats.avgDistance + (stats.verticalDispersionHeight / 2)
            
            minX = min(minX, ovalMinX)
            maxX = max(maxX, ovalMaxX)
            minY = min(minY, ovalMinY)
            maxY = max(maxY, ovalMaxY)
        }
        
        // Determine the largest span (width or height) to make the chart square
        let xSpan = maxX - minX
        let ySpan = maxY - minY
        let maxSpan = max(xSpan, ySpan) * 1.1 // Add 10% padding
        
        // Center the x-domain
        let avgX = (minX + maxX) / 2
        let xDomain = (avgX - maxSpan / 2)...(avgX + maxSpan / 2)
        
        // Center the y-domain
        let avgY = (minY + maxY) / 2
        let yDomain = (avgY - maxSpan / 2)...(avgY + maxSpan / 2)
        
        return (x: xDomain, y: yDomain)
    }
    
    private var chartXAxis: some AxisContent {
        if viewModel.chartType == .putting {
            return AxisMarks(values: ChartDisplay.Putting.xAxisMarks) { value in
                AxisGridLine()
                AxisValueLabel("\(Int(abs(value.as(Double.self) ?? 0)))")
            }
        } else if viewModel.chartType == .chipping || viewModel.chartType == .wedge {
            return AxisMarks(values: ChartDisplay.Chipping.xAxisMarks) { value in
                AxisGridLine()
                AxisValueLabel("\(Int(abs(value.as(Double.self) ?? 0)))")
            }
        } else {
            return AxisMarks(values: .automatic(desiredCount: 5)) { value in
                AxisGridLine()
                AxisValueLabel("\(Int(abs(value.as(Double.self) ?? 0)))")
            }
        }
    }

    private var chartYAxis: some AxisContent {
        if viewModel.chartType == .putting {
            return AxisMarks(values: ChartDisplay.Putting.yAxisMarks) { value in
                AxisGridLine()
                AxisValueLabel("\(Int(abs(value.as(Double.self) ?? 0)))")
            }
        } else if viewModel.chartType == .chipping || viewModel.chartType == .wedge {
            return AxisMarks(values: ChartDisplay.Chipping.yAxisMarks) { value in
                AxisGridLine()
                AxisValueLabel("\(Int(abs(value.as(Double.self) ?? 0)))")
            }
        } else {
            return AxisMarks(values: .automatic) { value in
                AxisGridLine()
                AxisValueLabel("\(Int(value.as(Double.self) ?? 0))")
            }
        }
    }

    private var chartXAxisLabel: String {
        switch viewModel.chartType {
        case .putting: return "Left/Right (in)"
        case .chipping, .wedge: return "Left/Right (ft)"
        case .fullShot: return "Lateral (yds)"
        }
    }

    private var chartYAxisLabel: String {
        switch viewModel.chartType {
        case .putting: return "Distance from Hole (in)"
        case .chipping, .wedge: return "Distance from Hole (ft)"
        case .fullShot: return "Distance from Centerline (yds)"
        }
    }
    
    private var pointXAxisLabel: String {
        switch viewModel.chartType {
        case .putting, .chipping, .wedge: return "Left/Right"
        case .fullShot: return "Lateral"
        }
    }

    private var pointYAxisLabel: String {
        switch viewModel.chartType {
        case .putting, .chipping, .wedge: return "Short/Long"
        case .fullShot: return "Distance"
        }
    }

    private var chartYScaleDomain: ClosedRange<Double> {
        if viewModel.chartType == .fullShot {
            return fullShotScaleDomains.y
        }
        let allPoints = viewModel.plotPoints
        guard !allPoints.isEmpty else { return 0...100 }

        let allY = allPoints.map { $0.distance }
        let minY = allY.min() ?? 0
        let maxY = allY.max() ?? 100
        
        let padding = (maxY - minY) * 0.1 // 10% padding
        
        return (minY - padding)...(maxY + padding)
    }
    
    private var chartXScaleDomain: ClosedRange<Double> {
        if viewModel.chartType == .fullShot {
            return fullShotScaleDomains.x
        }
        let allPoints = viewModel.plotPoints
        guard !allPoints.isEmpty else {
            switch viewModel.chartType {
            case .putting: return -36...36 // inches
            case .chipping, .wedge: return -15...15 // feet
            case .fullShot: return -50...50 // yards
            }
        }
        
        let allX = allPoints.map { $0.lateral }
        let minX = allX.min() ?? -50
        let maxX = allX.max() ?? 50
        
        let padding = (maxX - minX) * 0.1 // 10% padding
        
        return (minX - padding)...(maxX + padding)
    }
}

#Preview {
    let context = PersistenceController.preview.container.viewContext
    let request: NSFetchRequest<Shot> = Shot.fetchRequest()
    request.sortDescriptors = [NSSortDescriptor(keyPath: \Shot.created_on, ascending: false)]
    let allShots = try! context.fetch(request)
    let viewModel = ChartViewModel(allShots: allShots, filters: [], series: [], filterLogic: .and, chartType: .fullShot)
    return NavigationView {
        ChartView(viewModel: viewModel)
            .environment(\.managedObjectContext, context)
    }
}
