//
//  PointImplantInventoryApp.swift
//  PointImplantInventory
//
//  Created by Shawn Ismailov on 9/12/25.
//

import SwiftUI

@main
struct PointImplantInventoryApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
