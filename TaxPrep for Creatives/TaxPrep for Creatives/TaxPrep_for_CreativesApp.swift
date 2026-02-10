//
//  TaxPrep_for_CreativesApp.swift
//  TaxPrep for Creatives
//
//  Created by Ken on 2/9/26.
//

import SwiftUI
import SwiftData

@main
struct TaxPrep_for_CreativesApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Item.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
