//
//  DetailsView.swift
//  HackerNews
//
//  Created by Stefan Bayne on 11/16/22.
//

//
//  DetailsView.swift
//  HackerNews
//

import SwiftUI

/// Displays a publisher page and keeps the browser and retry actions in sync with it.
///
/// - Author: Stefan Bayne
/// - Since: 2022-11-16
struct DetailsView: View {
    let post: Post
    @State private var loadState = WebView.LoadState.loading
    @State private var currentPageURL: URL?
    @State private var retryURL: URL?
    @State private var attempt = 0

    private var url: URL {
        post.articleURL ?? post.discussionURL
    }

    var body: some View {
        WebView(url: retryURL ?? url, attempt: attempt, loadState: $loadState,
                currentPageURL: $currentPageURL)
            .overlay {
                switch loadState {
                case .loading:
                    ProgressView("Loading page")
                case .loaded:
                    EmptyView()
                case .failed(let failedURL):
                    VStack(spacing: 12) {
                        Text("Couldn’t load this page.")
                        Button("Try again") {
                            loadState = .loading
                            retryURL = failedURL
                            attempt += 1
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(uiColor: .systemBackground))
                }
            }
            .navigationTitle(post.source)
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(false)
            .toolbar(.visible, for: .navigationBar)
            .toolbar {
                SavedStoryButton(post: post)
                Link(destination: currentPageURL ?? url) {
                    Label("Open in browser", systemImage: "safari")
                }
            }
    }
}
