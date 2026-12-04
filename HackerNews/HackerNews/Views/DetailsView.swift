//
//  DetailsView.swift
//  HackerNews
//

import SwiftUI

/// Opens a story or discussion and uses the discussion when the post has no article URL.
///
/// - Author: Stefan Bayne
/// - Since: 2022-11-16
struct DetailsView: View {
    let post: Post
    var showsDiscussion = false
    @State private var loadState = WebView.LoadState.loading
    @State private var attempt = 0

    private var url: URL {
        showsDiscussion ? post.discussionURL : post.articleURL ?? post.discussionURL
    }

    var body: some View {
        WebView(url: url, loadState: $loadState)
            .id(attempt)
            .overlay {
                switch loadState {
                case .loading:
                    ProgressView("Loading page")
                case .loaded:
                    EmptyView()
                case .failed:
                    VStack(spacing: 12) {
                        Text("Couldn’t load this page.")
                        Button("Try again") {
                            loadState = .loading
                            attempt += 1
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(uiColor: .systemBackground))
                }
            }
            .navigationTitle(showsDiscussion || post.articleURL == nil ? "Discussion" : post.source)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
            .toolbar {
                Link(destination: url) {
                    Label("Open in browser", systemImage: "safari")
                }
            }
    }
}
