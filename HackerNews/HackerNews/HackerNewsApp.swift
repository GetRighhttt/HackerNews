//
//  HackerNewsApp.swift
//  HackerNews
//
//  Created by Stefan Bayne on 11/16/22.
//

import SwiftUI

/// Shares saved stories across the feed, saved list, and search.
///
/// - Author: Stefan Bayne
/// - Since: 2022-11-16
@main
struct HackerNewsApp: App {
    @StateObject private var savedStories = SavedStories()

    var body: some Scene {
        WindowGroup {
            ReaderTabs()
                .environmentObject(savedStories)
        }
    }
}

private struct ReaderTabs: View {
    @EnvironmentObject private var savedStories: SavedStories
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        TabView {
            ContentView()
                .tabItem { Label("Feed", systemImage: "newspaper") }
            SavedView()
                .tabItem { Label("Saved", systemImage: "bookmark") }
            SearchView()
                .tabItem { Label("Search", systemImage: "magnifyingglass") }
        }
        .tint(colorScheme == .dark ? Color(red: 1, green: 0.56, blue: 0.34)
              : Color(red: 0.73, green: 0.24, blue: 0.08))
        .alert("Couldn’t update Saved", isPresented: savedError) {
            Button("OK", role: .cancel) { savedStories.dismissError() }
        } message: {
            Text("Try again in a moment.")
        }
    }

    private var savedError: Binding<Bool> {
        Binding(get: { savedStories.didFail }, set: { if !$0 { savedStories.dismissError() } })
    }
}
