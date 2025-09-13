//
//  OperationDetailView.swift
//  PointImplantInventory
//
//  Created by Shawn Ismailov on 9/12/25.
//

import SwiftUI
import CoreData

struct OperationDetailView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    
    let operation: Operation
    
    @State private var showingDeleteConfirmation = false
    @State private var showingEditItem: ScanItem?
    
    private var scanItems: [ScanItem] {
        guard let items = operation.items as? Set<ScanItem> else { return [] }
        return Array(items).sorted { $0.gtin ?? "" < $1.gtin ?? "" }
    }

    var body: some View {
        NavigationStack {
            VStack {
                if scanItems.isEmpty {
                    emptyStateView
                } else {
                    scanItemsListView
                }
            }
            .navigationTitle(operation.name ?? "Operation")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button("Delete Operation", role: .destructive) {
                            showingDeleteConfirmation = true
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .alert("Delete Operation", isPresented: $showingDeleteConfirmation) {
                Button("Delete", role: .destructive) {
                    deleteOperation()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This will permanently delete the operation and all its items. This action cannot be undone.")
            }
            .sheet(item: $showingEditItem) { item in
                EditScanItemSheet(item: item)
            }
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "barcode.viewfinder")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            
            Text("No Items Scanned")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("Start scanning items to build your inventory list")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var scanItemsListView: some View {
        List {
            ForEach(scanItems, id: \.self) { item in
                ScanItemRowView(item: item) {
                    showingEditItem = item
                }
            }
            .onDelete(perform: deleteItems)
        }
    }
    
    private func deleteItems(offsets: IndexSet) {
        withAnimation {
            offsets.map { scanItems[$0] }.forEach(viewContext.delete)
            
            do {
                try viewContext.save()
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }
    
    private func deleteOperation() {
        withAnimation {
            viewContext.delete(operation)
            
            do {
                try viewContext.save()
                dismiss()
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }
}

struct ScanItemRowView: View {
    let item: ScanItem
    let onEdit: () -> Void
    
    @EnvironmentObject private var catalogService: GTINCatalogService
    
    private var catalogEntry: GTINCatalog? {
        guard let gtin = item.gtin else { return nil }
        return catalogService.lookupCatalogEntry(for: gtin)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(item.refCode ?? item.gtin ?? "Unknown")
                    .font(.headline)
                    .lineLimit(1)
                
                Spacer()
                
                Text("Qty: \(item.quantity)")
                    .font(.caption)
                    .foregroundColor(.blue)
            }
            
            if let productName = catalogEntry?.productName, !productName.isEmpty {
                Text(productName)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .lineLimit(2)
            }
            
            HStack {
                Text("GTIN: \(item.gtin ?? "Unknown")")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                if let productionDate = item.productionDate {
                    Text(productionDate, formatter: dateFormatter)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            HStack {
                Text("Lot: \(item.lotNumber ?? "Unknown")")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                if let productGroup = catalogEntry?.productGroup, !productGroup.isEmpty {
                    Spacer()
                    Text(productGroup)
                        .font(.caption)
                        .foregroundColor(.blue)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(4)
                }
            }
        }
        .padding(.vertical, 2)
        .swipeActions(edge: .trailing) {
            Button("Edit") {
                onEdit()
            }
            .tint(.blue)
            
            Button("Delete", role: .destructive) {
                // Delete action would be handled by parent
            }
        }
    }
}

struct EditScanItemSheet: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    
    let item: ScanItem
    
    @State private var quantity: Int
    @State private var lotNumber: String
    @State private var productionDate: Date
    
    init(item: ScanItem) {
        self.item = item
        self._quantity = State(initialValue: Int(item.quantity))
        self._lotNumber = State(initialValue: item.lotNumber ?? "")
        self._productionDate = State(initialValue: item.productionDate ?? Date())
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Item Details") {
                    HStack {
                        Text("GTIN")
                        Spacer()
                        Text(item.gtin ?? "Unknown")
                            .font(.system(.body, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Text("Ref Code")
                        Spacer()
                        Text(item.refCode ?? "Not found")
                            .foregroundColor(.secondary)
                    }
                }
                
                Section("Editable Fields") {
                    HStack {
                        Text("Quantity")
                        Spacer()
                        Stepper(value: $quantity, in: 1...999) {
                            Text("\(quantity)")
                                .frame(minWidth: 30)
                        }
                    }
                    
                    TextField("Lot Number", text: $lotNumber)
                        .textFieldStyle(.roundedBorder)
                    
                    DatePicker("Production Date", selection: $productionDate, displayedComponents: .date)
                }
            }
            .navigationTitle("Edit Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveChanges()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
    }
    
    private func saveChanges() {
        item.quantity = Int16(quantity)
        item.lotNumber = lotNumber
        item.productionDate = productionDate
        
        do {
            try viewContext.save()
            dismiss()
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }
    }
}

private let dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateStyle = .short
    return formatter
}()

#Preview {
    let context = CoreDataStack.preview.container.viewContext
    let operation = Operation(context: context)
    operation.id = UUID()
    operation.name = "Test Operation"
    operation.createdAt = Date()
    
    let item = ScanItem(context: context)
    item.id = UUID()
    item.gtin = "12345678901231"
    item.refCode = "REF-001"
    item.lotNumber = "LOT123"
    item.productionDate = Date()
    item.quantity = 5
    item.operation = operation
    
    return OperationDetailView(operation: operation)
        .environment(\.managedObjectContext, context)
}
