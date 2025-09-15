import SwiftUI
import CoreData

struct CustomAttributeListView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @State private var navigationPath = NavigationPath()
    @State private var showingNewAttributeSheet = false
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \CustomAttribute.name, ascending: true)],
        animation: .default)
    private var customAttributes: FetchedResults<CustomAttribute>
    
    var body: some View {
        NavigationStack(path: $navigationPath) {
            List {
                ForEach(customAttributes) { attribute in
                    NavigationLink(value: attribute) {
                        CustomAttributeRowView(attribute: attribute)
                    }
                    .foregroundColor(.appPrimaryAccent)
                }
            }
            .background(Color.appCreamyWhite)
            .navigationTitle("Custom Fields")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Add Field") {
                        showingNewAttributeSheet = true
                    }
                    .foregroundColor(.appPrimaryAccent)
                }
            }
            .navigationDestination(for: CustomAttribute.self) { attribute in
                CustomAttributeDetailView(attribute: attribute)
            }
            .sheet(isPresented: $showingNewAttributeSheet) {
                NewCustomAttributeView()
                    .onDisappear {
                        if let newAttribute = customAttributes.last {
                            navigationPath.append(newAttribute)
                        }
                    }
            }
        }
    }
}

struct CustomAttributeRowView: View {
    let attribute: CustomAttribute
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(attribute.name ?? "Untitled Field")
                .font(.headline)
                .foregroundColor(.appSoftBlack)
            Text(attribute.location == 0 ? "Pre-Shot" : "Post-Shot")
                .font(.caption)
                .foregroundColor(.appRichAccent)
        }
    }
}

#Preview {
    NavigationStack {
        CustomAttributeListView()
            .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
    }
} 