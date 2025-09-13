//
//  PointImplantInventoryApp.swift
//  PointImplantInventory
//
//  Created by Shawn Ismailov on 9/12/25.
//

import SwiftUI

@main
struct PointImplantInventoryApp: App {
    let coreDataStack = CoreDataStack.shared
    @StateObject private var catalogService = GTINCatalogService(persistentContainer: CoreDataStack.shared.container)

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, coreDataStack.container.viewContext)
                .environmentObject(catalogService)
                .task {
                    // Import bundled catalog on first launch
                    do {
                        try await catalogService.importBundledCatalogIfNeeded()
                    } catch {
                        print("Failed to import bundled catalog: \(error)")
                    }
                }
        }
    }
}
