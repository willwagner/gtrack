import SwiftUI
import CoreData

struct ClubCheatSheetView: View {
    // Fetch all owned clubs, excluding the Putter.
    @FetchRequest(
        sortDescriptors: [
            NSSortDescriptor(keyPath: \Club.club_type, ascending: true),
            NSSortDescriptor(keyPath: \Club.order, ascending: true)
        ],
        predicate: NSPredicate(format: "is_owned == true AND name != 'Putter'")
    )
    private var clubs: FetchedResults<Club>

    @State private var pdfURL: URL?

    var body: some View {
        VStack {
            Text("My Club Distances")
                .font(.title)
                .padding()

            Grid(alignment: .leading, horizontalSpacing: 20) {
                GridRow {
                    Text("Club").bold()
                    Text("Distance").bold()
                }
                .padding(.bottom, 5)

                Divider()

                ForEach(clubs) { club in
                    GridRow {
                        Text(club.name ?? "Unknown Club")
                        Text(clubPerformance(for: club))
                    }
                }
            }
            .padding()
            
            Spacer()
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: {
                    exportToPDF()
                }) {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
        .sheet(isPresented: Binding<Bool>(
            get: { self.pdfURL != nil },
            set: { if !$0 { self.pdfURL = nil } }
        )) {
            if let url = pdfURL {
                ShareSheet(activityItems: [url])
            }
        }
    }

    private func clubPerformance(for club: Club) -> String {
        let shots = Array(club.shots as? Set<Shot> ?? []).filter { $0.outcome == 1 && $0.type != 2 && $0.type != 3 }
        let recentShots = shots
            .filter { $0.club == club && $0.result_distance > 0 }
            .sorted { $0.created_on! > $1.created_on! }
            .prefix(50)
        
        let count = Double(recentShots.count)
        guard count > 0 else { return "No Data" }
        
        let avgDistance = recentShots.map { Double($0.adjustedDistance) }.reduce(0, +) / count
        
        let avgLateral = recentShots.map { Double($0.result_side) }.reduce(0, +) / count
        
        let sumOfSquaredDifferences = recentShots.reduce(0) { total, shot in
            let diff = Double(shot.result_side) - avgLateral
            return total + (diff * diff)
        }
        
        let stdDev = sqrt(sumOfSquaredDifferences / count)
        let dispersion = stdDev * 2
        
        return String(format: "%.0f yds (%.0f yds disp)", avgDistance, dispersion)
    }

    @MainActor
    private func exportToPDF() {
        let renderer = ImageRenderer(content: cheatSheetContentView)
        
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ClubCheatSheet.pdf")
        
        renderer.render { size, context in
            var box = CGRect(x: 0, y: 0, width: size.width, height: size.height)
            
            guard let pdf = CGContext(url as CFURL, mediaBox: &box, nil) else {
                return
            }
            
            pdf.beginPDFPage(nil)
            context(pdf)
            pdf.endPDFPage()
            pdf.closePDF()
            
            self.pdfURL = url
        }
    }

    private var cheatSheetContentView: some View {
        VStack {
            Text("My Club Distances")
                .font(.title)
                .padding()

            Grid(alignment: .leading, horizontalSpacing: 20) {
                GridRow {
                    Text("Club").bold()
                    Text("Distance").bold()
                }
                .padding(.bottom, 5)

                Divider()

                ForEach(clubs) { club in
                    GridRow {
                        Text(club.name ?? "Unknown Club")
                        Text(clubPerformance(for: club))
                    }
                }
            }
            .padding()
        }
    }
}


#Preview {
    NavigationView {
        ClubCheatSheetView()
            .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
    }
} 