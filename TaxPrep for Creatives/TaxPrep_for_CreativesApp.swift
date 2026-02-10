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
            CachedReceipt.self,
            Person.self,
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
            SplashView {
                MainTabView()
            }
        }
        .modelContainer(sharedModelContainer)
    }
}

// MARK: - Splash Screen

/// Displays the LaunchImage asset over the app content, then fades out.
private struct SplashView<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var isVisible = true

    var body: some View {
        ZStack {
            content

            if isVisible {
                ZStack {
                    Color("LaunchBackground")
                        .ignoresSafeArea()
                    Image("LaunchImage")
                        .resizable()
                        .scaledToFit()
                        .padding(40)
                }
                .transition(.opacity)
            }
        }
        .task {
            // Brief pause so the splash is readable, then fade out
            try? await Task.sleep(for: .seconds(1.5))
            withAnimation(.easeOut(duration: 0.4)) {
                isVisible = false
            }
        }
    }
}
