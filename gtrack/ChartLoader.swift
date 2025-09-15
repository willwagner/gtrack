import Foundation
import CoreData

class ChartLoader {
    private var viewContext: NSManagedObjectContext
    private var customAttributes: [CustomAttribute] = []

    init(context: NSManagedObjectContext) {
        self.viewContext = context
        fetchCustomAttributes()
    }

    private func fetchCustomAttributes() {
        let request: NSFetchRequest<CustomAttribute> = CustomAttribute.fetchRequest()
        do {
            customAttributes = try viewContext.fetch(request)
        } catch {
            print("Failed to fetch custom attributes: \(error)")
        }
    }

    func rehydrate(savedChart: SavedChart) -> (name: String, filters: [ChartBuilderItem], series: [ChartSeriesItem], filterLogic: FilterLogic) {
        let name = savedChart.name ?? ""
        let filterLogic: FilterLogic = FilterLogicValue.toFilterLogic(savedChart.filterLogic)
        
        let filters = (savedChart.filters?.allObjects as? [SavedChartFilter] ?? []).compactMap { savedFilter -> ChartBuilderItem? in
            let field: ChartField
            if savedFilter.isCustom {
                guard let attrId = UUID(uuidString: savedFilter.fieldName ?? ""),
                      let attribute = customAttributes.first(where: { $0.id == attrId }) else { return nil }
                field = .custom(attribute)
            } else {
                guard let builtIn = BuiltInField(rawValue: savedFilter.fieldName ?? "") else { return nil }
                field = .builtIn(builtIn)
            }
            
            guard let jsonData = savedFilter.valueJSON?.data(using: .utf8),
                  let value = try? JSONDecoder().decode(FilterValue.self, from: jsonData) else { return nil }
            
            return ChartBuilderItem(field: field, value: value, chartType: .fullShot)
        }

        let series = (savedChart.series?.allObjects as? [SavedChartSeries] ?? []).compactMap { savedSeries -> ChartSeriesItem? in
            let field: ChartField
            if savedSeries.isCustom {
                guard let attrId = UUID(uuidString: savedSeries.fieldName ?? ""),
                      let attribute = customAttributes.first(where: { $0.id == attrId }) else { return nil }
                field = .custom(attribute)
            } else {
                guard let builtIn = BuiltInField(rawValue: savedSeries.fieldName ?? "") else { return nil }
                field = .builtIn(builtIn)
            }
            
            guard let jsonData = savedSeries.valuesJSON?.data(using: .utf8),
                  let values = try? JSONDecoder().decode(SeriesValue.self, from: jsonData) else { return nil }

            return ChartSeriesItem(field: field, values: values, chartType: .fullShot)
        }
        
        return (name, filters, series, filterLogic)
    }
} 