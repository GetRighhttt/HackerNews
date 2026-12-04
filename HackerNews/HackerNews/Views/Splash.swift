//
//  Splash.swift
//  HackerNews
//
//  Created by Stefan Bayne on 11/16/22.
//

import SwiftUI

/// Displays the Hacker News mark briefly before opening the feed.
///
/// - Author: Stefan Bayne
/// - Since: 2022-11-16
struct Splash: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isVisible = true

    var body: some View {
        ZStack {
            ContentView()
                .allowsHitTesting(!isVisible)
                .accessibilityHidden(isVisible)

            if isVisible {
                ZStack {
                    (colorScheme == .dark ? Color(white: 0.11) : Color(red: 0.98, green: 0.96, blue: 0.92))
                        .ignoresSafeArea()

                    VStack(spacing: 16) {
                        HackerNewsMark(size: 64)
                            .padding(12)
                            .background(Color(white: 0.11), in: RoundedRectangle(cornerRadius: 20))
                        Text("Hacker News")
                            .font(.title.bold())
                            .accessibilityAddTraits(.isHeader)
                    }
                    .padding(24)
                }
                .transition(reduceMotion ? .identity : .opacity)
                .zIndex(1)
                .task {
                    do {
                        try await Task.sleep(for: .milliseconds(800))
                    } catch {
                        return
                    }

                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                        isVisible = false
                    }
                }
            }
        }
    }
}

struct HackerNewsMark: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: "text.alignleft")
            .font(.system(size: size * 0.53, weight: .heavy))
            .frame(width: size, height: size)
            .foregroundStyle(.black)
            .background(Color(red: 1, green: 0.49, blue: 0.24),
                        in: RoundedRectangle(cornerRadius: size * 0.19))
            .accessibilityHidden(true)
    }
}
