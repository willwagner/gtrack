import SwiftUI
import CoreData

struct NewReportView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var reportName: String = ""

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Report Details")) {
                    TextField("Report Name", text: $reportName)
                }
            }
            .navigationTitle("New Custom Report")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveReport()
                    }
                    .disabled(reportName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
    
    private func saveReport() {
        let newReport = Report(context: viewContext)
        newReport.id = UUID()
        newReport.name = reportName.trimmingCharacters(in: .whitespacesAndNewlines)
        newReport.created_on = Date()
        
        do {
            try viewContext.save()
            dismiss()
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }
    }
}

#Preview {
    NewReportView()
} 