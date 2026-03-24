//
//  DregsApp.swift
//  Dregs
//
//  Created by Melissa Williams on 3/24/26.
//

import SwiftUI
import CoreData

@main
struct DregsApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
