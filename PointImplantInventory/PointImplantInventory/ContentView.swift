//
//  ContentView.swift
//  PointImplantInventory
//
//  Created by Shawn Ismailov on 9/12/25.
//

import SwiftUI
import CoreData

struct ContentView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Operation.createdAt, ascending: true)],
        animation: .default)
    private var operations: FetchedResults<Operation>

    var body: some View {
        NavigationView {
            List {
                ForEach(operations) { operation in
                    NavigationLink {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Operation: \(operation.operationName ?? "Unnamed")")
                                .font(.headline)
                            if let createdAt = operation.createdAt {
                                Text("Created: \(createdAt, formatter: dateFormatter)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            if let id = operation.id {
                                Text("ID: \(id.uuidString)")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding()
                    } label: {
                        VStack(alignment: .leading) {
                            Text(operation.operationName ?? "Unnamed Operation")
                                .font(.headline)
                            if let createdAt = operation.createdAt {
                                Text(createdAt, formatter: dateFormatter)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
                .onDelete(perform: deleteOperations)
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    EditButton()
                }
                ToolbarItem {
                    Button(action: addOperation) {
                        Label("Add Operation", systemImage: "plus")
                    }
                }
            }
            Text("Select an operation")
        }
    }

    private func addOperation() {
        withAnimation {
            let newOperation = Operation(context: viewContext)
            newOperation.id = UUID()
            newOperation.operationName = "New Operation \(operations.count + 1)"
            newOperation.createdAt = Date()

            do {
                try viewContext.save()
            } catch {
                // Replace this implementation with code to handle the error appropriately.
                // fatalError() causes the application to generate a crash log and terminate. You should not use this function in a shipping application, although it may be useful during development.
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }

    private func deleteOperations(offsets: IndexSet) {
        withAnimation {
            offsets.map { operations[$0] }.forEach(viewContext.delete)

            do {
                try viewContext.save()
            } catch {
                // Replace this implementation with code to handle the error appropriately.
                // fatalError() causes the application to generate a crash log and terminate. You should not use this function in a shipping application, although it may be useful during development.
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }
}

private let dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateStyle = .short
    formatter.timeStyle = .medium
    return formatter
}()

#Preview {
    ContentView().environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
