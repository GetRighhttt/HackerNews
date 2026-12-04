//
//  ContentView.swift
//  HackerNews
//

import SwiftUI

/// Shows the front-page feed and routes articles and discussions into the in-app browser.
///
/// - Author: Stefan Bayne
/// - Since: 2022-11-16
struct ContentView: View {
    private enum Destination: Hashable {
        case article(Post)
        case discussion(Post)
    }

    @State private var path: [Destination] = []
    @StateObject private var feed = NewsFeed()
    @Environment(\.colorScheme) private var colorScheme

    private var accent: Color {
        colorScheme == .dark
            ? Color(red: 1, green: 0.56, blue: 0.34)
            : Color(red: 0.73, green: 0.24, blue: 0.08)
    }

    private var paper: Color {
        colorScheme == .dark
            ? Color(red: 0.10, green: 0.09, blue: 0.08)
            : Color(red: 0.98, green: 0.96, blue: 0.92)
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                frontPageHeader
                    .feedRow()

                if feed.didFail {
                    status("Couldn’t load the front page.")
                        .feedRow()
                }

                if feed.posts.isEmpty && !feed.didFail {
                    if feed.isLoading || !feed.hasLoaded {
                        ProgressView("Loading stories")
                            .padding(.vertical, 28)
                            .feedRow()
                    } else {
                        status("No stories to show.")
                            .feedRow()
                    }
                }

                ForEach(feed.posts) { post in
                    story(post, isLead: post.id == feed.posts.first?.id)
                        .feedRow()
                }

                if let page = feed.nextPage, !feed.posts.isEmpty {
                    paginationFooter
                        .feedRow()
                        .onAppear { loadNextPageIfNeeded() }
                        .onChange(of: page) { _ in loadNextPageIfNeeded() }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
            .background(paper.ignoresSafeArea())
            .safeAreaInset(edge: .top, spacing: 0) { masthead }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .article(let post):
                    DetailsView(post: post)
                case .discussion(let post):
                    DetailsView(post: post, showsDiscussion: true)
                }
            }
            .refreshable { await feed.refresh() }
            .task {
                if !feed.hasLoaded { await feed.refresh() }
            }
        }
        .tint(accent)
    }

    private var paginationFooter: some View {
        Group {
            if feed.isLoadingMore {
                ProgressView("Loading more stories")
            } else {
                Button(feed.didFailLoadingMore ? "Retry loading more stories" : "Load more stories") {
                    Task { await feed.loadMore() }
                }
                .buttonStyle(.bordered)
                .disabled(feed.isLoading)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }

    private func loadNextPageIfNeeded() {
        Task { await feed.loadMore(automatically: true) }
    }

    private var masthead: some View {
        HStack(spacing: 12) {
            HackerNewsMark(size: 32)

            Text("Hacker News")
                .font(.system(.title2, design: .default, weight: .black))
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: 672)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(Color(white: 0.11), ignoresSafeAreaEdges: [])
    }

    private var frontPageHeader: some View {
        HStack {
            Text("Front page")
                .font(.footnote.monospaced().weight(.semibold))
                .textCase(.uppercase)
                .tracking(1.5)
                .foregroundStyle(accent)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if !feed.posts.isEmpty {
                Text("\(feed.posts.count) stories")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 20)
        .padding(.bottom, 10)
    }

    private func story(_ post: Post, isLead: Bool) -> some View {
        let ink: Color = isLead ? .white : .primary
        let secondaryInk: Color = isLead ? .white.opacity(0.88) : .secondary
        let layout = footerLayout

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                path.append(.article(post))
            } label: {
                VStack(alignment: .leading, spacing: 7) {
                    Text(post.source)
                        .font(.caption.monospaced().weight(.semibold))
                        .foregroundStyle(isLead ? secondaryInk : accent)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text(post.title)
                        .font(.system(isLead ? .title : .title3, design: .serif, weight: .bold))
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            layout {
                Label("\(post.points) points", systemImage: "arrow.up")
                    .foregroundStyle(secondaryInk)
                Button {
                    path.append(.discussion(post))
                } label: {
                    Label(post.numComments.map { "\($0) comments" } ?? "Discussion",
                          systemImage: "bubble.left")
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(ink)
                .accessibilityHint("Opens the Hacker News discussion")
            }
            .font(.caption.monospacedDigit().weight(.medium))
        }
        .padding(.horizontal, isLead ? 18 : 0)
        .padding(.top, isLead ? 18 : 13)
        .padding(.bottom, isLead ? 4 : 0)
        .background {
            if isLead {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(red: 0.53, green: 0.17, blue: 0.08))
            }
        }
        .overlay(alignment: .bottom) {
            if !isLead { Rectangle().fill(Color.primary.opacity(0.16)).frame(height: 1) }
        }
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    private var footerLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 16))
    }

    private func status(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(message).foregroundStyle(.secondary)
            Button("Try again") { Task { await feed.refresh() } }
                .buttonStyle(.bordered)
        }
        .padding(.vertical, 20)
    }
}

private extension View {
    func feedRow() -> some View {
        listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}
