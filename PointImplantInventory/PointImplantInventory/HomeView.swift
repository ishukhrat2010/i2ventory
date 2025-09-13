//
//  HomeView.swift
//  PointImplantInventory
//
//  Created by Shawn Ismailov on 9/12/25.
//

import SwiftUI
import CoreData

struct HomeView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @State private var showingNewOperation = false
    @State private var showingSettings = false

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Operation.createdAt, ascending: false)],
        animation: .default)
    private var operations: FetchedResults<Operation>

    var body: some View {
        NavigationStack {
            VStack {
                if operations.isEmpty {
                    emptyStateView
                } else {
                    operationsListView
                }
            }
            .navigationTitle("Operations")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingSettings = true }) {
                        Image(systemName: "gearshape")
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { showingNewOperation = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingNewOperation) {
                NewOperationView()
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "barcode.viewfinder")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            
            Text("No Operations Yet")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("Create your first operation to start scanning inventory")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button("Create Operation") {
                showingNewOperation = true
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var operationsListView: some View {
        List {
            ForEach(operations) { operation in
                NavigationLink(destination: OperationDetailView(operation: operation)) {
                    OperationRowView(operation: operation)
                }
            }
            .onDelete(perform: deleteOperations)
        }
    }
    
    private func deleteOperations(offsets: IndexSet) {
        withAnimation {
            offsets.map { operations[$0] }.forEach(viewContext.delete)
            
            do {
                try viewContext.save()
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }
}

struct OperationRowView: View {
    let operation: Operation
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(operation.name ?? "Unnamed Operation")
                .font(.headline)
                .lineLimit(1)
            
            HStack {
                if let warehouse = operation.warehouse {
                    Text(warehouse.name ?? "Unknown Warehouse")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Text(operation.createdAt ?? Date(), formatter: dateFormatter)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            if let items = operation.items, items.count > 0 {
                Text("\(items.count) items")
                    .font(.caption2)
                    .foregroundColor(.blue)
            }
        }
        .padding(.vertical, 2)
    }
}

private let dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateStyle = .short
    formatter.timeStyle = .short
    return formatter
}()

#Preview {
    HomeView()
        .environment(\.managedObjectContext, CoreDataStack.preview.container.viewContext)
}
