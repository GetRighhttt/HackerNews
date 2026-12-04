//
//  HackerNewsApp.swift
//  HackerNews
//
//  Created by Stefan Bayne on 11/16/22.
//

import SwiftUI

/// Starts the Hacker News reader from its launch screen.
///
/// - Author: Stefan Bayne
/// - Since: 2022-11-16
@main
struct HackerNewsApp: App {
    var body: some Scene {
        WindowGroup {
            Splash()
        }
    }
}
