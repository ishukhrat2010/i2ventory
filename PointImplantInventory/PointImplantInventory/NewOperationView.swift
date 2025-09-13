//
//  NewOperationView.swift
//  PointImplantInventory
//
//  Created by Shawn Ismailov on 9/12/25.
//

import SwiftUI
import CoreData

struct NewOperationView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var operationName = ""
    @State private var selectedWarehouse: Warehouse?
    @State private var showingScanView = false
    @State private var createdOperation: Operation?
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Warehouse.name, ascending: true)],
        animation: .default)
    private var warehouses: FetchedResults<Warehouse>

    var body: some View {
        NavigationStack {
            Form {
                Section("Operation Details") {
                    TextField("Operation Name", text: $operationName)
                        .textFieldStyle(.roundedBorder)
                }
                
                Section("Warehouse") {
                    if warehouses.isEmpty {
                        Text("No warehouses available")
                            .foregroundColor(.secondary)
                    } else {
                        Picker("Warehouse", selection: $selectedWarehouse) {
                            ForEach(warehouses, id: \.self) { warehouse in
                                Text(warehouse.name ?? "Unknown")
                                    .tag(warehouse as Warehouse?)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }
            }
            .navigationTitle("New Operation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Continue") {
                        createOperation()
                    }
                    .disabled(operationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                // Select default warehouse if available
                if selectedWarehouse == nil {
                    selectedWarehouse = warehouses.first { $0.isDefault } ?? warehouses.first
                }
            }
            .fullScreenCover(isPresented: $showingScanView) {
                if let operation = createdOperation {
                    ScanView(operation: operation)
                }
            }
        }
    }
    
    private func createOperation() {
        let trimmedName = operationName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }
        
        let newOperation = Operation(context: viewContext)
        newOperation.id = UUID()
        newOperation.name = trimmedName
        newOperation.createdAt = Date()
        newOperation.warehouse = selectedWarehouse
        
        do {
            try viewContext.save()
            createdOperation = newOperation
            showingScanView = true
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }
    }
}

#Preview {
    NewOperationView()
        .environment(\.managedObjectContext, CoreDataStack.preview.container.viewContext)
}
