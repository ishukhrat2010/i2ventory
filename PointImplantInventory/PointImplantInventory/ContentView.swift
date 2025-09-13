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

    var body: some View {
        HomeView()
    }
}

#Preview {
    ContentView().environment(\.managedObjectContext, CoreDataStack.preview.container.viewContext)
}
