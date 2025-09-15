import Foundation
import CoreData

class ChartDataManager: ObservableObject {
    private var viewContext: NSManagedObjectContext

    init(context: NSManagedObjectContext) {
        self.viewContext = context
    }

    func saveChart(name: String, filters: [ChartBuilderItem], series: [ChartSeriesItem], filterLogic: FilterLogic, chartType: ChartType) throws {
        let chart = SavedChart(context: viewContext)
        chart.id = UUID()
        chart.name = name
        chart.created_on = Date()
        chart.filterLogic = FilterLogicValue.from(filterLogic)
        chart.chartType = ChartTypeValue.from(chartType)

        for filterItem in filters {
            let savedFilter = SavedChartFilter(context: viewContext)
            savedFilter.id = UUID()
            
            switch filterItem.field {
            case .builtIn(let builtInField):
                savedFilter.fieldName = builtInField.rawValue
                savedFilter.isCustom = false
            case .custom(let customAttr):
                savedFilter.fieldName = customAttr.id?.uuidString
                savedFilter.isCustom = true
            }

            let jsonData = try JSONEncoder().encode(filterItem.value)
            savedFilter.valueJSON = String(data: jsonData, encoding: .utf8)
            chart.addToFilters(savedFilter)
        }

        for seriesItem in series {
            let savedSeries = SavedChartSeries(context: viewContext)
            savedSeries.id = UUID()
            
            switch seriesItem.field {
            case .builtIn(let builtInField):
                savedSeries.fieldName = builtInField.rawValue
                savedSeries.isCustom = false
            case .custom(let customAttr):
                savedSeries.fieldName = customAttr.id?.uuidString
                savedSeries.isCustom = true
            }

            let jsonData = try JSONEncoder().encode(seriesItem.values)
            savedSeries.valuesJSON = String(data: jsonData, encoding: .utf8)
            chart.addToSeries(savedSeries)
        }

        try viewContext.save()
    }
    
    func updateChartName(for chart: SavedChart, with newName: String) {
        chart.name = newName
        do {
            try viewContext.save()
        } catch {
            print("Failed to update chart name: \(error)")
        }
    }
} 