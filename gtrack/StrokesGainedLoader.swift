import Foundation

class StrokesGainedLoader {
    static let shared = StrokesGainedLoader()
    
    private(set) var data: StrokesGainedData?
    
    private init() {
        loadData()
    }
    
    private func loadData() {
        guard let url = Bundle.main.url(forResource: "strokes_gained_data", withExtension: "json") else {
            print("Failed to find strokes_gained_data.json")
            return
        }
        
        do {
            let jsonData = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            self.data = try decoder.decode(StrokesGainedData.self, from: jsonData)
        } catch {
            print("Failed to load or parse strokes_gained_data.json: \(error)")
        }
    }
}
