//
//  GTINCatalogService.swift
//  PointImplantInventory
//
//  Created by Shawn Ismailov on 9/12/25.
//

import Foundation
import CoreData

/// Service for managing GTIN catalog data with CSV import and fast in-memory lookup
class GTINCatalogService: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var catalogCount: Int = 0
    @Published var lastImportDate: Date?
    @Published var isLoading: Bool = false
    
    // MARK: - Private Properties
    
    private let persistentContainer: NSPersistentContainer
    private var gtinToRefCodeMap: [String: String] = [:]
    private let mapQueue = DispatchQueue(label: "com.pointimplant.gtinmap", attributes: .concurrent)
    
    // MARK: - Initialization
    
    init(persistentContainer: NSPersistentContainer) {
        self.persistentContainer = persistentContainer
        loadInMemoryMap()
        updateCatalogStats()
    }
    
    // MARK: - Public Methods
    
    /// Lookup reference code for a GTIN using in-memory map
    /// - Parameter gtin: 14-digit GTIN
    /// - Returns: Reference code if found, nil otherwise
    func lookupRefCode(for gtin: String) -> String? {
        return mapQueue.sync {
            return gtinToRefCodeMap[gtin]
        }
    }
    
    /// Lookup full catalog entry for a GTIN
    /// - Parameter gtin: 14-digit GTIN
    /// - Returns: GTINCatalog entry if found, nil otherwise
    func lookupCatalogEntry(for gtin: String) -> GTINCatalog? {
        let context = persistentContainer.viewContext
        let request: NSFetchRequest<GTINCatalog> = GTINCatalog.fetchRequest()
        request.predicate = NSPredicate(format: "gtin == %@", gtin)
        request.fetchLimit = 1
        
        do {
            return try context.fetch(request).first
        } catch {
            print("Error looking up catalog entry: \(error)")
            return nil
        }
    }
    
    /// Import catalog from CSV file, replacing existing data
    /// - Parameter url: URL to CSV file
    /// - Throws: Import errors
    func importCatalog(from url: URL) async throws {
        isLoading = true
        defer { isLoading = false }
        
        // Parse CSV file
        let catalogData = try await parseCSV(from: url)
        
        // Import to Core Data in background
        try await importToCoreData(catalogData)
        
        // Rebuild in-memory map
        loadInMemoryMap()
        updateCatalogStats()
    }
    
    /// Import bundled catalog on first launch
    func importBundledCatalogIfNeeded() async throws {
        // Check if catalog already exists
        let context = persistentContainer.viewContext
        let request: NSFetchRequest<GTINCatalog> = GTINCatalog.fetchRequest()
        let count = try context.count(for: request)
        
        if count > 0 {
            // Catalog already exists, just load the map
            loadInMemoryMap()
            updateCatalogStats()
            return
        }
        
        // Import bundled catalog
        guard let bundledURL = Bundle.main.url(forResource: "gtin_catalog", withExtension: "csv") else {
            throw CatalogError.bundledCatalogNotFound
        }
        
        try await importCatalog(from: bundledURL)
    }
    
    /// Clear all catalog data
    func clearCatalog() async throws {
        isLoading = true
        defer { isLoading = false }
        
        try await persistentContainer.performBackgroundTask { context in
            let request: NSFetchRequest<NSFetchRequestResult> = GTINCatalog.fetchRequest()
            let deleteRequest = NSBatchDeleteRequest(fetchRequest: request)
            try context.execute(deleteRequest)
            try context.save()
        }
        
        // Clear in-memory map
        mapQueue.async(flags: .barrier) {
            self.gtinToRefCodeMap.removeAll()
        }
        
        updateCatalogStats()
    }
    
    // MARK: - Private Methods
    
    /// Parse CSV file and return catalog data
    private func parseCSV(from url: URL) async throws -> [CatalogRow] {
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let content = try String(contentsOf: url, encoding: .utf8)
                    let lines = content.components(separatedBy: .newlines)
                    guard lines.count > 1 else {
                        continuation.resume(throwing: CatalogError.invalidCSVFormat)
                        return
                    }
                    
                    // Skip header line
                    let dataLines = Array(lines.dropFirst())
                    var catalogData: [CatalogRow] = []
                    
                    for line in dataLines {
                        guard !line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
                        
                        let columns = line.components(separatedBy: ",")
                        guard columns.count >= 4 else { continue }
                        
                        let row = CatalogRow(
                            ref_code: columns[0].trimmingCharacters(in: .whitespacesAndNewlines),
                            product_name: columns[1].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : columns[1].trimmingCharacters(in: .whitespacesAndNewlines),
                            product_group: columns[2].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : columns[2].trimmingCharacters(in: .whitespacesAndNewlines),
                            gtin: columns[3].trimmingCharacters(in: .whitespacesAndNewlines)
                        )
                        catalogData.append(row)
                    }
                    
                    continuation.resume(returning: catalogData)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
    
    /// Import catalog data to Core Data using batch operations
    private func importToCoreData(_ catalogData: [CatalogRow]) async throws {
        try await persistentContainer.performBackgroundTask { context in
            // Clear existing data
            let request: NSFetchRequest<NSFetchRequestResult> = GTINCatalog.fetchRequest()
            let deleteRequest = NSBatchDeleteRequest(fetchRequest: request)
            try context.execute(deleteRequest)
            
            // Batch insert new data
            let batchInsertRequest = NSBatchInsertRequest(entity: GTINCatalog.entity(), objects: catalogData.map { row in
                [
                    "gtin": row.gtin,
                    "refCode": row.ref_code,
                    "productName": row.product_name as Any,
                    "productGroup": row.product_group as Any
                ]
            })
            
            batchInsertRequest.resultType = .objectIDs
            let result = try context.execute(batchInsertRequest) as! NSBatchInsertResult
            
            // Merge changes to main context
            if let objectIDs = result.result as? [NSManagedObjectID] {
                let changes = [NSInsertedObjectsKey: objectIDs]
                NSManagedObjectContext.mergeChanges(fromRemoteContextSave: changes, into: [self.persistentContainer.viewContext])
            }
            
            try context.save()
        }
    }
    
    /// Load in-memory map from Core Data
    private func loadInMemoryMap() {
        let context = persistentContainer.viewContext
        let request: NSFetchRequest<GTINCatalog> = GTINCatalog.fetchRequest()
        
        do {
            let catalogs = try context.fetch(request)
            mapQueue.async(flags: .barrier) { [weak self] in
                self?.gtinToRefCodeMap.removeAll()
                for catalog in catalogs {
                    if let gtin = catalog.gtin, let refCode = catalog.refCode {
                        self?.gtinToRefCodeMap[gtin] = refCode
                    }
                }
            }
        } catch {
            print("Error loading GTIN catalog map: \(error)")
        }
    }
    
    /// Update catalog statistics
    private func updateCatalogStats() {
        let context = persistentContainer.viewContext
        let request: NSFetchRequest<GTINCatalog> = GTINCatalog.fetchRequest()
        
        do {
            catalogCount = try context.count(for: request)
            
            // Get last import date from the most recent catalog entry
            request.sortDescriptors = [NSSortDescriptor(key: "gtin", ascending: false)]
            request.fetchLimit = 1
            if (try? context.fetch(request).first) != nil {
                // Use a simple heuristic: if we have data, assume it was imported recently
                lastImportDate = Date()
            } else {
                lastImportDate = nil
            }
        } catch {
            print("Error updating catalog stats: \(error)")
            catalogCount = 0
            lastImportDate = nil
        }
    }
}

// MARK: - Supporting Types

/// CSV row structure for catalog import
private struct CatalogRow: Codable {
    let ref_code: String
    let product_name: String?
    let product_group: String?
    let gtin: String
}

/// Catalog service errors
enum CatalogError: Error, LocalizedError {
    case bundledCatalogNotFound
    case invalidCSVFormat
    case importFailed
    
    var errorDescription: String? {
        switch self {
        case .bundledCatalogNotFound:
            return "Bundled catalog file not found"
        case .invalidCSVFormat:
            return "Invalid CSV format. Expected columns: ref_code, product_name, product_group, gtin"
        case .importFailed:
            return "Failed to import catalog data"
        }
    }
}
