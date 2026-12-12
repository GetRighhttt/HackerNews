//
//  SearchView.swift
//  HackerNews
//
//  Created by Stefan Bayne on 12/6/26.
//

//
//  SearchView.swift
//  HackerNews
//

import SwiftUI

struct SearchView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @StateObject private var model = SearchViewModel()
    @State private var path: [StoryDestination] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                filters
                content
            }
            .listStyle(.plain)
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .storyDestinations()
            .searchable(text: binding(\.query), placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Search Hacker News")
            .onSubmit(of: .search) { model.submit() }
        }
    }

    private var filters: some View {
        Section {
            if typeSize.isAccessibilitySize {
                scopePicker.pickerStyle(.menu)
            } else {
                scopePicker.pickerStyle(.segmented)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    orderPicker
                    periodPicker
                }
                VStack(alignment: .leading, spacing: 0) {
                    orderPicker
                    periodPicker
                }
            }
        }
    }

    private var scopePicker: some View {
        Picker("Search in", selection: binding(\.scope)) {
            ForEach(SearchScope.allCases, id: \.self) { scope in
                Text(scope.title).tag(scope)
            }
        }
    }

    private var orderPicker: some View {
        Picker("Sort", selection: binding(\.order)) {
            ForEach(SearchOrder.allCases, id: \.self) { order in
                Text(order.title).tag(order)
            }
        }
        .pickerStyle(.menu)
    }

    private var periodPicker: some View {
        Picker("Date", selection: binding(\.period)) {
            ForEach(SearchPeriod.allCases, id: \.self) { period in
                Text(period.title).tag(period)
            }
        }
        .pickerStyle(.menu)
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .idle:
            EmptyView()
        case .loading:
            ProgressView("Searching")
        case .failed:
            VStack(alignment: .leading, spacing: 8) {
                Text("Couldn’t load search results.")
                Button("Try again") { model.submit() }
                    .buttonStyle(.bordered)
            }
            .padding(.vertical, 8)
        case .results(let results):
            if results.items.isEmpty {
                Text("No results found.")
                    .foregroundStyle(.secondary)
            }

            ForEach(results.items) { result in
                row(for: result)
            }

            if results.nextPage != nil {
                switch results.pagination {
                case .ready:
                    Button("Load more results") { model.loadMore() }
                case .loading:
                    ProgressView("Loading more results")
                case .failed:
                    Button("Retry loading more results") { model.loadMore() }
                }
            }
        }
    }

    @ViewBuilder private func row(for result: SearchResult) -> some View {
        switch result {
        case .story(let post):
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    path.append(.article(post))
                } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(post.source)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                        Text(post.title)
                            .font(.system(.headline, design: .serif))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    path.append(.discussion(post))
                } label: {
                    Label(post.numComments.map { "\($0) comments" } ?? "Discussion", systemImage: "bubble.left")
                        .font(.caption)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
                .accessibilityHint("Opens the discussion")
            }
        case .comment(let comment):
            Button {
                path.append(.comment(storyID: comment.storyID, commentID: comment.id, title: comment.storyTitle))
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Text(comment.storyTitle)
                        .font(.system(.headline, design: .serif))
                    Text(comment.excerpt)
                        .lineLimit(3)
                    if let author = comment.author {
                        Text(author)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the comment in its discussion")
            .accessibilityIdentifier("search.comment")
        }
    }

    private func binding<Value: Equatable>(_ keyPath: WritableKeyPath<SearchInput, Value>) -> Binding<Value> {
        Binding { model.input[keyPath: keyPath] } set: { model.update(keyPath, to: $0) }
    }
}
