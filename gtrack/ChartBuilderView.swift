import SwiftUI
import CoreData

struct ChartBuilderView: View {
    @Environment(\.managedObjectContext) private var viewContext
    let chartType: ChartType
    @State private var filters: [ChartBuilderItem] = []
    @State private var series: [ChartSeriesItem] = []
    @State private var sheetContext: SheetContext?
    @State private var filterLogic: FilterLogic = .and

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Club.order, ascending: true)],
        predicate: NSPredicate(format: "is_owned == true AND club_type == %d", ClubType.putter)
    )
    private var ownedPutters: FetchedResults<Club>
    
    enum SheetContext: Identifiable {
        case addFilter
        case addSeries
        case editFilter(ChartBuilderItem)
        case editSeries(ChartSeriesItem)

        var id: String {
            switch self {
            case .addFilter: return "addFilter"
            case .addSeries: return "addSeries"
            case .editFilter(let item): return "filter-\(item.id)"
            case .editSeries(let item): return "series-\(item.id)"
            }
        }
    }

    var body: some View {
        Form {
            Section {
                ForEach(filters) { filter in
                    Button(action: {
                        sheetContext = .editFilter(filter)
                    }) {
                        HStack {
                            Text(filter.description)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundColor(.gray)
                        }
                    }
                }
                .onDelete { indexSet in
                    filters.remove(atOffsets: indexSet)
                }

                if filters.count > 1 {
                    VStack(alignment: .leading) {
                        Text("Apply Filters With").font(.caption)
                        Picker("Apply Filters With", selection: $filterLogic) {
                            ForEach(FilterLogic.allCases) { logic in
                                Text(logic.rawValue).tag(logic)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                
                Button("Add Filter") {
                    sheetContext = .addFilter
                }

            } header: {
                Text("Filters")
            }

            Section {
                ForEach(series, id: \.id) { s in
                    Button(action: {
                        sheetContext = .editSeries(s)
                    }) {
                        HStack {
                            Text(s.description)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundColor(.gray)
                        }
                    }
                }
                .onDelete { indexSet in
                    series.remove(atOffsets: indexSet)
                }
                
                Button("Add Series") {
                    sheetContext = .addSeries
                }
            } header: {
                Text("Show")
            }

            NavigationLink("Generate Chart") {
                let allShots = fetchShots(for: chartType, context: viewContext)
                let viewModel = ChartViewModel(allShots: allShots, filters: filters, series: series, filterLogic: filterLogic, chartType: chartType)
                ChartView(viewModel: viewModel)
            }
        }
        .navigationTitle(navigationTitleFor(chartType: chartType))
        .sheet(item: $sheetContext) { context in
            switch context {
            case .addFilter:
                let newItem = ChartBuilderItem(field: .builtIn(.course), value: .string(""), chartType: chartType)
                EditChartBuilderItemView(item: newItem, chartType: chartType) { savedItem in
                    filters.append(savedItem)
                }
            case .addSeries:
                let newItem = ChartSeriesItem(field: .builtIn(.course), values: .strings([]), chartType: chartType)
                EditSeriesView(item: newItem, chartType: chartType) { savedItem in
                    series.append(savedItem)
                }
            case .editFilter(let item):
                EditChartBuilderItemView(item: item, chartType: chartType)
            case .editSeries(let item):
                EditSeriesView(item: item, chartType: chartType) { savedItem in
                    if let index = series.firstIndex(where: { $0.id == savedItem.id }) {
                        series[index] = savedItem
                    }
                }
            }
        }
    }

    private func navigationTitleFor(chartType: ChartType) -> String {
        switch chartType {
        case .fullShot:
            return "Shot Chart Builder"
        case .wedge:
            return "Wedge Chart Builder"
        case .chipping:
            return "Chipping Chart Builder"
        case .putting:
            return "Putting Chart Builder"
        }
    }

    private func fetchShots(for chartType: ChartType, context: NSManagedObjectContext) -> [Shot] {
        let request: NSFetchRequest<Shot> = Shot.fetchRequest()
        
        // Always filter for well-hit shots first.
        let wellHitPredicate = NSPredicate(format: "outcome != %d", ShotOutcome.mishit)

        var typePredicate: NSPredicate?
        switch chartType {
        case .fullShot:
            let excludedTypes: [Int16] = [ShotType.chip, ShotType.putt, ShotType.wedge]
            typePredicate = NSPredicate(format: "NOT (type IN %@)", excludedTypes)
        case .wedge:
            typePredicate = NSPredicate(format: "type == %d", ShotType.wedge)
        case .chipping:
            typePredicate = NSPredicate(format: "type == %d", ShotType.chip)
        case .putting:
            typePredicate = NSPredicate(format: "type == %d", ShotType.putt)
        }
        
        if let typePredicate = typePredicate {
            request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [wellHitPredicate, typePredicate])
        } else {
            request.predicate = wellHitPredicate
        }
        
        do {
            return try context.fetch(request)
        } catch {
            print("Error fetching shots: \(error)")
            return []
        }
    }
}

extension ChartBuilderItem {
    var description: String {
        let valueStr: String
        switch value {
        case .string(let str):
            valueStr = str
        case .range(let min, let max):
            if case .builtIn(let builtInField) = field, builtInField == .lateral {
                let minDir = min < 0 ? "Left" : "Right"
                let maxDir = max < 0 ? "Left" : "Right"
                let unit = field.unit(for: chartType)
                valueStr = "\(abs(min)) \(unit) \(minDir) to \(abs(max)) \(unit) \(maxDir)"
            } else if case .builtIn(let builtInField) = field, (builtInField == .distance || builtInField == .adjustedDistance) && chartType == .putting {
                valueStr = "Between \(Int(min)) to \(Int(max)) ft"
            } else {
                let unit = field.unit(for: chartType)
                valueStr = "Between \(Int(min)) to \(Int(max)) \(unit)"
            }
        case .dateRange(let start, let end):
            valueStr = "\(start.formatted(date: .abbreviated, time: .omitted)) - \(end.formatted(date: .abbreviated, time: .omitted))"
        case .pointRange(let range):
            if case .builtIn(let builtInField) = field, builtInField == .lie {
                let xMin = range.xMin, yMin = range.yMin, xMax = range.xMax, yMax = range.yMax
                let xMinDir = xMin > 0 ? "R" : "L"
                let xMaxDir = xMax > 0 ? "R" : "L"
                let yMinDir = yMin > 0 ? "U" : "D"
                let yMaxDir = yMax > 0 ? "U" : "D"
                valueStr = "Side: \(abs(xMin))\(xMinDir) to \(abs(xMax))\(xMaxDir), Slope: \(abs(yMin))\(yMinDir) to \(abs(yMax))\(yMaxDir)"
            } else {
                valueStr = "x: (\(range.xMin)-\(range.xMax)), y: (\(range.yMin)-\(range.yMax))"
            }
        }
        return "\(field.name): \(valueStr)"
    }
}

#Preview {
    NavigationView {
        ChartBuilderView(chartType: .fullShot)
            .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
    }
}

#Preview("Edit Item") {
                EditChartBuilderItemView(item: ChartBuilderItem(field: .builtIn(.club), value: .string("Driver"), chartType: .fullShot), chartType: .fullShot)
} 
