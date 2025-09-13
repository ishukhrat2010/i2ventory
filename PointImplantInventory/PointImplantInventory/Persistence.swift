//
//  Persistence.swift
//  PointImplantInventory
//
//  Created by Shawn Ismailov on 9/12/25.
//

import CoreData

/// Core Data stack with background context support
class CoreDataStack: ObservableObject {
    static let shared = CoreDataStack()

    @MainActor
    static let preview: CoreDataStack = {
        let result = CoreDataStack(inMemory: true)
        let viewContext = result.container.viewContext
        
        // Create sample data for preview
        let warehouse = Warehouse(context: viewContext)
        warehouse.id = UUID()
        warehouse.name = "Main Warehouse"
        warehouse.isDefault = true
        
        for i in 0..<5 {
            let newOperation = Operation(context: viewContext)
            newOperation.id = UUID()
            newOperation.name = "Sample Operation \(i + 1)"
            newOperation.createdAt = Date()
            newOperation.warehouse = warehouse
        }
        
        do {
            try viewContext.save()
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }
        return result
    }()

    let container: NSPersistentContainer

    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "PointImplantInventory")
        
        if inMemory {
            container.persistentStoreDescriptions.first!.url = URL(fileURLWithPath: "/dev/null")
        } else {
            // Configure persistent store for better performance
            let storeDescription = container.persistentStoreDescriptions.first!
            storeDescription.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
            storeDescription.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
        }
        
        container.loadPersistentStores(completionHandler: { (storeDescription, error) in
            if let error = error as NSError? {
                fatalError("Unresolved error \(error), \(error.userInfo)")
            }
        })
        
        // Configure contexts
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }
    
    /// Perform work on a background context
    /// - Parameter block: Block to execute on background context
    func performBackgroundTask(_ block: @escaping (NSManagedObjectContext) -> Void) {
        container.performBackgroundTask(block)
    }
    
    /// Save the main context
    func save() {
        let context = container.viewContext
        
        if context.hasChanges {
            do {
                try context.save()
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }
}

// MARK: - Legacy Support

typealias PersistenceController = CoreDataStack
