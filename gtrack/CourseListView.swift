import SwiftUI
import CoreData

struct CourseListView: View {
    var onCourseSelected: ((Course) -> Void)?
    
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Course.name, ascending: true)],
        animation: .default)
    private var courses: FetchedResults<Course>

    @State private var showingAddCourseSheet = false

    var body: some View {
        List {
            ForEach(courses) { course in
                if let onCourseSelected = onCourseSelected {
                    Button(action: { onCourseSelected(course) }) {
                        Text(course.name ?? "Unknown Course")
                    }
                } else {
                    Text(course.name ?? "Unknown Course")
                }
            }
            .onDelete(perform: deleteCourses)
        }
        .navigationTitle("Manage Courses")
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Done") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: { showingAddCourseSheet = true }) {
                    Label("Add Course", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAddCourseSheet) {
            NewCourseView()
        }
    }

    private func deleteCourses(offsets: IndexSet) {
        withAnimation {
            offsets.map { courses[$0] }.forEach(viewContext.delete)

            do {
                try viewContext.save()
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }
}

#Preview {
    NavigationView {
        CourseListView()
            .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
    }
} 