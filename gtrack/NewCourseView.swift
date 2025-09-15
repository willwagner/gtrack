import SwiftUI
import CoreData

/**
 A view for adding a new golf course to Core Data.
 It allows the user to input a name for the new course.
 */
struct NewCourseView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) var dismiss

    var onSave: ((Course) -> Void)? // New completion handler to pass the created course

    @State private var courseName: String = ""

    var body: some View {
        NavigationView {
            Form {
                Section("New Course Details") {
                    TextField("Course Name", text: $courseName)
                }
            }
            .navigationTitle("Add New Course")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveCourse()
                        dismiss()
                    }
                    .disabled(courseName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) // Disable save if name is empty
                }
            }
        }
    }

    /// Saves the new golf course to Core Data.
    private func saveCourse() {
        let newCourse = Course(context: viewContext)
        newCourse.id = UUID()
        newCourse.name = courseName.trimmingCharacters(in: .whitespacesAndNewlines)
        newCourse.created_on = Date()

        do {
            try viewContext.save()
            print("New course '\(newCourse.name ?? "")' saved successfully.")
            onSave?(newCourse) // Call the completion handler with the new course
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error saving new course: \(nsError), \(nsError.userInfo)")
        }
    }
}

/// Preview provider for NewCourseView.
#Preview {
    NewCourseView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
} 