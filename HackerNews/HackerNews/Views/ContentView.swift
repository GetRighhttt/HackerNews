//
//  ContentView.swift
//  HackerNews
//
//  Created by Stefan Bayne on 11/16/22.
//

//
//  ContentView.swift
//  HackerNews
//

import SwiftUI

/// Shows the chosen feed and opens its articles and discussions.
///
/// - Author: Stefan Bayne
/// - Since: 2022-11-16
struct ContentView: View {
    @State private var path: [StoryDestination] = []
    @State private var visibleStories: [FeedSection: String] = [:]
    @State private var pendingScrollRestore: FeedSection?
    @StateObject private var feed = NewsFeed()
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize

    private var accent: Color {
        colorScheme == .dark
            ? Color(red: 1, green: 0.56, blue: 0.34)
            : Color(red: 0.73, green: 0.24, blue: 0.08)
    }

    private var secondaryInk: Color {
        colorScheme == .dark ? .secondary : Color(red: 0.38, green: 0.36, blue: 0.34)
    }

    var body: some View {
        NavigationStack(path: $path) {
            feedList(in: feed.section)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
                .background(Color("LaunchPaper").ignoresSafeArea())
                .safeAreaInset(edge: .top, spacing: 0) {
                    VStack(spacing: 0) {
                        masthead
                        feedControls
                    }
                }
                .navigationTitle("Hacker News")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(path.isEmpty ? .hidden : .visible, for: .navigationBar)
                .storyDestinations()
                .refreshable { await feed.refresh() }
                .task {
                    if !feed.hasLoaded { await feed.refresh() }
                }
        }
        .tint(accent)
    }

    private func feedList(in section: FeedSection) -> some View {
        ScrollViewReader { scroll in
            List {
                if feed.didFail {
                    let message = feed.posts.isEmpty ? "Couldn’t load stories." : "Couldn’t refresh stories."
                    status(message)
                        .feedRow()
                } else if feed.posts.isEmpty {
                    if feed.isLoading || !feed.hasLoaded {
                        loadingStories
                            .feedRow()
                    } else {
                        status("No stories to show.")
                            .feedRow()
                    }
                }

                ForEach(feed.posts) { post in
                    story(post, in: section)
                        .feedRow()
                        .background {
                            GeometryReader { row in
                                Color.clear.preference(
                                    key: FeedStoryPositions.self,
                                    value: [post.id: row.frame(in: .named("feed")).maxY]
                                )
                            }
                        }
                        .id(post.id)
                }

                if let page = feed.nextPage, !feed.posts.isEmpty {
                    paginationFooter
                        .feedRow()
                        .onAppear { loadNextPageIfNeeded(in: section) }
                        .onChange(of: page) { _ in loadNextPageIfNeeded(in: section) }
                        .onChange(of: feed.isLoading) { isLoading in
                            if !isLoading { loadNextPageIfNeeded(in: section) }
                        }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .coordinateSpace(name: "feed")
            .id(section)
            .onPreferenceChange(FeedStoryPositions.self) { positions in
                guard feed.section == section, pendingScrollRestore != section,
                      let firstVisible = feed.posts.first(where: { (positions[$0.id] ?? 0) > 0 }),
                      visibleStories[section] != firstVisible.id
                else { return }
                visibleStories[section] = firstVisible.id
            }
            .task(id: section) {
                guard pendingScrollRestore == section else { return }
                await Task.yield()
                guard !Task.isCancelled, feed.section == section else { return }
                if let id = visibleStories[section], feed.posts.contains(where: { $0.id == id }) {
                    scroll.scrollTo(id, anchor: .top)
                }
                pendingScrollRestore = nil
            }
        }
    }

    private var loadingStories: some View {
        VStack(alignment: .leading, spacing: 16) {
            ProgressView("Loading stories")
                .foregroundStyle(secondaryInk)

            ForEach(0..<2) { _ in
                VStack(alignment: .leading, spacing: 8) {
                    loadingLine(width: 74, height: 8)
                    loadingLine(width: 260, height: 12)
                    loadingLine(width: 170, height: 12)
                }
                .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 20)
    }

    private func loadingLine(width: CGFloat, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(Color.primary.opacity(0.08))
            .frame(maxWidth: width)
            .frame(height: height)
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

    private func loadNextPageIfNeeded(in section: FeedSection) {
        Task {
            guard feed.section == section else { return }
            await feed.loadMore(automatically: true)
        }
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

    private var feedControls: some View {
        Group {
            if typeSize.isAccessibilitySize {
                sectionMenu(FeedSection.allCases, title: feed.section.title)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 18) {
                        sectionButton(.frontPage)
                        sectionButton(.latest)

                        let extraSections: [FeedSection] = [.ask, .show, .best, .jobs]
                        let moreSelected = extraSections.contains(feed.section)
                        sectionMenu(extraSections, title: moreSelected ? feed.section.title : "More feeds")
                            .foregroundStyle(moreSelected ? accent : Color.primary)
                    }
                    .fixedSize(horizontal: true, vertical: false)

                    sectionMenu(FeedSection.allCases, title: feed.section.title)
                }
            }
        }
        .font(.subheadline.weight(.semibold))
        .frame(maxWidth: 672, alignment: .leading)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
        .background(Color("LaunchPaper"))
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.primary.opacity(0.16)).frame(height: 1)
        }
    }

    private func sectionButton(_ section: FeedSection) -> some View {
        let isSelected = feed.section == section

        return Button {
            select(section)
        } label: {
            Text(section.title)
                .foregroundStyle(isSelected ? accent : Color.primary)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
                .overlay(alignment: .bottom) {
                    if isSelected { Rectangle().fill(accent).frame(height: 2) }
                }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("feed.\(section)")
    }

    private func sectionMenu(_ sections: [FeedSection], title: String) -> some View {
        Menu {
            ForEach(sections, id: \.self) { section in
                Button {
                    select(section)
                } label: {
                    if feed.section == section {
                        Label(section.title, systemImage: "checkmark")
                    } else {
                        Text(section.title)
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(title)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Feed section")
        .accessibilityValue(feed.section.title)
        .accessibilityIdentifier("feed.sections")
    }

    private func select(_ section: FeedSection) {
        guard feed.section != section else { return }
        pendingScrollRestore = section
        Task { await feed.select(section) }
    }

    private func story(_ post: Post, in section: FeedSection) -> some View {
        let isLead = section == .frontPage && post.id == feed.posts.first?.id
        let ink: Color = isLead ? .white : .primary
        let storySecondaryInk: Color = isLead ? .white.opacity(0.88) : secondaryInk

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                path.append(.article(post))
            } label: {
                VStack(alignment: .leading, spacing: 7) {
                    Text(post.source)
                        .font(.caption.monospaced().weight(.semibold))
                        .foregroundStyle(isLead ? storySecondaryInk : accent)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .truncationMode(.middle)

                    Text(post.title)
                        .font(.system(isLead ? .title : .title3, design: .serif, weight: .bold))
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            footerLayout {
                if section == .latest, let postedAt = post.postedAt {
                    Label {
                        Text(postedAt, format: .relative(presentation: .numeric, unitsStyle: .abbreviated))
                    } icon: {
                        Image(systemName: "clock")
                    }
                    .foregroundStyle(storySecondaryInk)
                } else if let points = post.points {
                    Label("\(points) points", systemImage: "arrow.up")
                        .foregroundStyle(storySecondaryInk)
                }
                Button {
                    path.append(.discussion(post))
                } label: {
                    Label(post.numComments.map { "\($0) comments" } ?? "Discussion",
                          systemImage: "bubble.left")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(ink)
                .accessibilityHint("Opens the Hacker News discussion")
                .accessibilityIdentifier("feed.discussion")

                SavedStoryButton(post: post)
                    .buttonStyle(.plain)
                    .foregroundStyle(ink)
                    .accessibilityIdentifier("feed.save")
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

    private var footerLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 8))
    }

    private func status(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(message).foregroundStyle(secondaryInk)
            Button("Try again") { Task { await feed.refresh() } }
                .buttonStyle(.bordered)
        }
        .padding(.vertical, 20)
    }
}

private struct FeedStoryPositions: PreferenceKey {
    static let defaultValue: [String: CGFloat] = [:]

    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, position in position })
    }
}

private extension View {
    func feedRow() -> some View {
        listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}
