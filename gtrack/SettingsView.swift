//
//  SettingsView.swift
//  gtrack
//
//  Created by Will Wagner on 7/9/25.
//

import SwiftUI
import CoreData

/**
 A comprehensive settings view for the golf tracking app.
 It provides access to customization, data management, and app configuration options.
 */
struct SettingsView: View {
    @Environment(\.managedObjectContext) private var viewContext
    
    @State private var showingCustomFields = false
    @State private var showingClubSelection = false
    @State private var showingCourseList = false
    @State private var showingOnboarding = false
    @State private var showingTermsOfService = false
    @State private var showingDeleteConfirmation = false
    @State private var showingDeleteSuccessAlert = false
    @State private var confirmationText = ""
    @State private var showingShareSheet = false
    @State private var showingExportAlert = false
    @State private var exportURL: URL?

    @AppStorage("strokesGainedBenchmark") private var strokesGainedBenchmark: String = "Scratch"
    @AppStorage("trendTrackingPeriod") private var trendTrackingPeriod: Int = 14
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Club.order, ascending: true)],
        predicate: NSPredicate(format: "is_custom == true")
    )
    private var customClubs: FetchedResults<Club>
    
    var body: some View {
        NavigationView {
            List {
                // About Section
                Section(header: Text("About").foregroundColor(.appSoftBlack)) {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.appRichAccent)
                    }
                    
                    Button("View Terms of Service") {
                        showingTermsOfService = true
                    }
                    .foregroundColor(.appPrimaryAccent)
                }
                
                // User Preferences Section
                Section(header: Text("User Preferences").foregroundColor(.appSoftBlack)) {
                    Picker("Compare Strokes Gained with", selection: $strokesGainedBenchmark) {
                        Text("PGA Tour Pro").tag("PGA_Tour")
                        Text("Scratch Handicap").tag("Scratch")
                        Text("5 Handicap").tag("Five_Hdcp")
                    }
                    
                    Picker("Trend Tracking Period", selection: $trendTrackingPeriod) {
                        Text("14 days").tag(14)
                        Text("28 days").tag(28)
                        Text("90 days").tag(90)
                    }
                }

                // Configuration Section
                Section(header: Text("Configuration").foregroundColor(.appSoftBlack)) {
                    Button("Manage Clubs") {
                        showingClubSelection = true
                    }
                    .foregroundColor(.appPrimaryAccent)
                    
                    Button("Manage Courses") {
                        showingCourseList = true
                    }
                    .foregroundColor(.appPrimaryAccent)
                    
                    Button("Manage Custom Fields") {
                        showingCustomFields = true
                    }
                    .foregroundColor(.appPrimaryAccent)
                }

                // Custom Club Management Section
                Section(header: Text("Custom Clubs").foregroundColor(.appSoftBlack)) {
                    ForEach(customClubs) { club in
                        Text(club.name ?? "Unknown Club")
                    }
                    .onDelete(perform: deleteClub)
                }
                
                // Data Management Section
                Section(header: Text("Data Management").foregroundColor(.appSoftBlack)) {
                    Button("Export Data") {
                        if let csvData = generateCSV() {
                            let temporaryDirectoryURL = FileManager.default.temporaryDirectory
                            let fileURL = temporaryDirectoryURL.appendingPathComponent("gtrack_export.csv")
                            
                            do {
                                try csvData.write(to: fileURL)
                                self.exportURL = fileURL
                                self.showingShareSheet = true
                            } catch {
                                self.showingExportAlert = true
                            }
                        } else {
                            showingExportAlert = true
                        }
                    }
                    .foregroundColor(.appPrimaryAccent)
                    
                    Button("Delete All Data") {
                        showingDeleteConfirmation = true
                    }
                    .foregroundColor(.red)
                }
                
                // Run Welcome Wizard Button
                Section {
                    Button("Run Welcome Wizard") {
                        showingOnboarding = true
                    }
                    .foregroundColor(.appPrimaryAccent)
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .background(Color.appCreamyWhite)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(Color.appNeutralStone, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .sheet(isPresented: $showingCustomFields) {
                NavigationView {
                    CustomAttributeListView()
                }
            }
            .sheet(isPresented: $showingClubSelection) {
                NavigationView {
                    ClubSelectionView()
                }
            }
            .sheet(isPresented: $showingCourseList) {
                NavigationView {
                    CourseListView()
                }
            }
            .sheet(isPresented: $showingOnboarding) {
                OnboardingView(onComplete: {
                    showingOnboarding = false
                })
            }
            .sheet(isPresented: $showingTermsOfService) {
                TermsOfServiceView()
            }
            .alert("Delete All Data", isPresented: $showingDeleteConfirmation) {
                TextField("Type 'delete' to confirm", text: $confirmationText)
                    .autocapitalization(.none)
                Button("Delete", role: .destructive) {
                    if confirmationText == "delete" {
                        deleteAllData()
                        showingDeleteSuccessAlert = true
                    }
                }
                .disabled(confirmationText != "delete")
                Button("Cancel", role: .cancel) {
                    confirmationText = ""
                }
            } message: {
                Text("This will permanently delete all your games and shots, but keep your clubs. This action cannot be undone. Please type 'delete' to confirm.")
            }
            .sheet(isPresented: $showingShareSheet) {
                if let url = exportURL {
                    ShareSheet(activityItems: [url])
                }
            }
            .alert("Export Failed", isPresented: $showingExportAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Could not export data. There may be no data to export or an error occurred.")
            }
            .alert("Success", isPresented: $showingDeleteSuccessAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("All your data has been successfully deleted.")
            }
        }
    }
    
    private func deleteClub(at offsets: IndexSet) {
        for index in offsets {
            let club = customClubs[index]
            viewContext.delete(club)
        }
        
        do {
            try viewContext.save()
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }
    }
    
    private func deleteAllData() {
        let entities = ["Shot", "Game", "Course", "CustomAttribute", "AttributeOption", "ShotAttributeValue"]
        for entity in entities {
            let fetchRequest: NSFetchRequest<NSFetchRequestResult> = NSFetchRequest(entityName: entity)
            let deleteRequest = NSBatchDeleteRequest(fetchRequest: fetchRequest)
            
            do {
                try viewContext.execute(deleteRequest)
            } catch {
                print("Error deleting \(entity): \(error)")
            }
        }
        
        // Reset the context to reflect the changes in the UI
        viewContext.reset()
        NotificationCenter.default.post(name: NotificationNames.dataDeleted, object: nil)
    }
    
    private func generateCSV() -> Data? {
        let privateContext = PersistenceController.shared.container.newBackgroundContext()
        let fetchRequest: NSFetchRequest<Shot> = Shot.fetchRequest()
        
        var csvString: String?
        
        privateContext.performAndWait {
            do {
                let shots = try privateContext.fetch(fetchRequest)
                
                guard !shots.isEmpty else {
                    csvString = nil
                    return
                }
                
                var localCsvString = "Date,Game,Club,Shot Type,Target Distance,Result Distance,Result Side,Result Up/Down,Lie Type,Wind Speed,Wind Direction,Target Height\n"
                
                for shot in shots {
                    let date = shot.created_on?.formatted() ?? ""
                    let game = shot.game?.course?.name ?? ""
                    let club = shot.club?.name ?? ""
                    let shotType = shotTypeString(for: shot.type)
                    let targetDistance = "\(shot.target_distance)"
                    let resultDistance = "\(shot.result_distance)"
                    let resultSide = "\(shot.result_side)"
                    let resultUpdown = "\(shot.result_updown)"
                    let lieType = "\(shot.lie_type)"
                    let windSpeed = "\(shot.target_wind_speed)"
                    let windDirection = "\(shot.target_wind_direction)"
                    let targetHeight = "\(shot.target_height)"
                    
                    localCsvString.append("\(date),\(game),\(club),\(shotType),\(targetDistance),\(resultDistance),\(resultSide),\(resultUpdown),\(lieType),\(windSpeed),\(windDirection),\(targetHeight)\n")
                }
                
                csvString = localCsvString
            } catch {
                csvString = nil
            }
        }
        
        return csvString?.data(using: .utf8)
    }

    private func shotTypeString(for type: Int16) -> String {
        switch type {
        case 0: return "Full Shot"
        case 1: return "Putt"
        case 2: return "Chip"
        case 3: return "Wedge"
        default: return "Unknown"
        }
    }
}

// MARK: - Supporting Views

struct TermsOfServiceView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Terms of Service")
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundColor(.appSoftBlack)
                    
                    Text("This is a placeholder for the Terms of Service content.")
                        .foregroundColor(.appRichAccent)
                    
                    Spacer()
                }
                .padding()
            }
            .background(Color.appCreamyWhite)
            .navigationTitle("Terms of Service")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}



/// Preview provider for SettingsView.
#Preview {
    SettingsView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
} 
