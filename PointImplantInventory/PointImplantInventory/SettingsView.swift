//
//  SettingsView.swift
//  PointImplantInventory
//
//  Created by Shawn Ismailov on 9/12/25.
//

import SwiftUI
import CoreData
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var catalogService: GTINCatalogService
    
    @State private var showingDocumentPicker = false
    @State private var showingClearCatalogConfirmation = false
    @State private var showingAddWarehouse = false
    @State private var showingEditWarehouse: Warehouse?
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Warehouse.name, ascending: true)],
        animation: .default)
    private var warehouses: FetchedResults<Warehouse>

    var body: some View {
        NavigationStack {
            List {
                warehousesSection
                gtinCatalogSection
                exportSection
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showingDocumentPicker) {
                DocumentPicker(
                    allowedContentTypes: [UTType.commaSeparatedText],
                    onDocumentPicked: importCatalog
                )
            }
            .sheet(isPresented: $showingAddWarehouse) {
                AddWarehouseSheet()
            }
            .sheet(item: $showingEditWarehouse) { warehouse in
                EditWarehouseSheet(warehouse: warehouse)
            }
            .alert("Clear Catalog", isPresented: $showingClearCatalogConfirmation) {
                Button("Clear", role: .destructive) {
                    Task {
                        try? await catalogService.clearCatalog()
                    }
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This will permanently delete all catalog data. This action cannot be undone.")
            }
        }
    }
    
    private var warehousesSection: some View {
        Section("Warehouses") {
            ForEach(warehouses, id: \.self) { warehouse in
                HStack {
                    VStack(alignment: .leading) {
                        Text(warehouse.name ?? "Unknown")
                            .font(.headline)
                        
                        if warehouse.isDefault {
                            Text("Default")
                                .font(.caption)
                                .foregroundColor(.blue)
                        }
                    }
                    
                    Spacer()
                    
                    Button("Edit") {
                        showingEditWarehouse = warehouse
                    }
                    .buttonStyle(.bordered)
                }
            }
            .onDelete(perform: deleteWarehouses)
            
            Button("Add Warehouse") {
                showingAddWarehouse = true
            }
            .foregroundColor(.blue)
        }
    }
    
    private var gtinCatalogSection: some View {
        Section("GTIN Catalog") {
            HStack {
                Text("Total Items")
                Spacer()
                Text("\(catalogService.catalogCount)")
                    .foregroundColor(.secondary)
            }
            
            if let lastImport = catalogService.lastImportDate {
                HStack {
                    Text("Last Import")
                    Spacer()
                    Text(lastImport, formatter: dateFormatter)
                        .foregroundColor(.secondary)
                }
            }
            
            Button("Import Catalog CSV") {
                showingDocumentPicker = true
            }
            .foregroundColor(.blue)
            
            Button("Clear Catalog", role: .destructive) {
                showingClearCatalogConfirmation = true
            }
            .disabled(catalogService.catalogCount == 0)
        }
    }
    
    private var exportSection: some View {
        Section("Export") {
            NavigationLink("Export Operations") {
                ExportOperationsView()
            }
        }
    }
    
    private func deleteWarehouses(offsets: IndexSet) {
        withAnimation {
            let warehousesToDelete = offsets.map { warehouses[$0] }
            
            for warehouse in warehousesToDelete {
                // Don't allow deletion of default warehouse
                if warehouse.isDefault {
                    continue
                }
                
                // Don't allow deletion if warehouse has operations
                if let operations = warehouse.operations, operations.count > 0 {
                    continue
                }
                
                viewContext.delete(warehouse)
            }
            
            do {
                try viewContext.save()
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }
    
    private func importCatalog(url: URL) {
        Task {
            do {
                try await catalogService.importCatalog(from: url)
            } catch {
                print("Failed to import catalog: \(error)")
            }
        }
    }
}

struct AddWarehouseSheet: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var warehouseName = ""
    @State private var isDefault = false
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Warehouse Details") {
                    TextField("Warehouse Name", text: $warehouseName)
                        .textFieldStyle(.roundedBorder)
                    
                    Toggle("Set as Default", isOn: $isDefault)
                }
            }
            .navigationTitle("Add Warehouse")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveWarehouse()
                    }
                    .disabled(warehouseName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
    
    private func saveWarehouse() {
        let trimmedName = warehouseName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }
        
        // If setting as default, unset other defaults
        if isDefault {
            let request: NSFetchRequest<Warehouse> = Warehouse.fetchRequest()
            request.predicate = NSPredicate(format: "isDefault == YES")
            
            do {
                let existingDefaults = try viewContext.fetch(request)
                for warehouse in existingDefaults {
                    warehouse.isDefault = false
                }
            } catch {
                print("Error updating existing defaults: \(error)")
            }
        }
        
        let newWarehouse = Warehouse(context: viewContext)
        newWarehouse.id = UUID()
        newWarehouse.name = trimmedName
        newWarehouse.isDefault = isDefault
        
        do {
            try viewContext.save()
            dismiss()
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }
    }
}

struct EditWarehouseSheet: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    
    let warehouse: Warehouse
    
    @State private var warehouseName: String
    @State private var isDefault: Bool
    
    init(warehouse: Warehouse) {
        self.warehouse = warehouse
        self._warehouseName = State(initialValue: warehouse.name ?? "")
        self._isDefault = State(initialValue: warehouse.isDefault)
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Warehouse Details") {
                    TextField("Warehouse Name", text: $warehouseName)
                        .textFieldStyle(.roundedBorder)
                    
                    Toggle("Set as Default", isOn: $isDefault)
                }
            }
            .navigationTitle("Edit Warehouse")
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
                    .disabled(warehouseName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
    
    private func saveChanges() {
        let trimmedName = warehouseName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }
        
        // If setting as default, unset other defaults
        if isDefault && !warehouse.isDefault {
            let request: NSFetchRequest<Warehouse> = Warehouse.fetchRequest()
            request.predicate = NSPredicate(format: "isDefault == YES")
            
            do {
                let existingDefaults = try viewContext.fetch(request)
                for existingWarehouse in existingDefaults {
                    existingWarehouse.isDefault = false
                }
            } catch {
                print("Error updating existing defaults: \(error)")
            }
        }
        
        warehouse.name = trimmedName
        warehouse.isDefault = isDefault
        
        do {
            try viewContext.save()
            dismiss()
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }
    }
}

struct ExportOperationsView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var catalogService: GTINCatalogService
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Operation.createdAt, ascending: false)],
        animation: .default)
    private var operations: FetchedResults<Operation>
    
    var body: some View {
        NavigationStack {
            List {
                ForEach(operations, id: \.self) { operation in
                    Button(action: { exportOperation(operation) }) {
                        VStack(alignment: .leading) {
                            Text(operation.name ?? "Unnamed Operation")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            Text(operation.createdAt ?? Date(), formatter: dateFormatter)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Export Operations")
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
    
    private func exportOperation(_ operation: Operation) {
        let csvContent = generateCSV(for: operation)
        
        let activityViewController = UIActivityViewController(
            activityItems: [csvContent],
            applicationActivities: nil
        )
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController?.present(activityViewController, animated: true)
        }
    }
    
    private func generateCSV(for operation: Operation) -> String {
        var csv = "operation_name,created_at_iso,warehouse,gtin,ref_code,product_name,product_group,lot_number,production_date_iso,quantity\n"
        
        let operationName = operation.name ?? "Unnamed"
        let createdAt = operation.createdAt?.ISO8601Format() ?? ""
        let warehouseName = operation.warehouse?.name ?? ""
        
        if let items = operation.items as? Set<ScanItem> {
            for item in items {
                let gtin = item.gtin ?? ""
                let refCode = item.refCode ?? ""
                let lotNumber = item.lotNumber ?? ""
                let productionDate = item.productionDate?.ISO8601Format() ?? ""
                let quantity = item.quantity
                
                // Lookup additional product information
                let catalogEntry = catalogService.lookupCatalogEntry(for: gtin)
                let productName = catalogEntry?.productName ?? ""
                let productGroup = catalogEntry?.productGroup ?? ""
                
                csv += "\"\(operationName)\",\"\(createdAt)\",\"\(warehouseName)\",\"\(gtin)\",\"\(refCode)\",\"\(productName)\",\"\(productGroup)\",\"\(lotNumber)\",\"\(productionDate)\",\"\(quantity)\"\n"
            }
        }
        
        return csv
    }
}

struct DocumentPicker: UIViewControllerRepresentable {
    let allowedContentTypes: [UTType]
    let onDocumentPicked: (URL) -> Void
    
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: allowedContentTypes)
        picker.delegate = context.coordinator
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: DocumentPicker
        
        init(_ parent: DocumentPicker) {
            self.parent = parent
        }
        
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            parent.onDocumentPicked(url)
        }
    }
}

private let dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateStyle = .short
    formatter.timeStyle = .short
    return formatter
}()

#Preview {
    SettingsView()
        .environment(\.managedObjectContext, CoreDataStack.preview.container.viewContext)
        .environmentObject(GTINCatalogService(persistentContainer: CoreDataStack.preview.container))
}
