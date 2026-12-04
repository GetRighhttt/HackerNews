//
//  Network.swift
//  HackerNews
//

import Foundation
import Combine

/// Loads and deduplicates the Algolia front page with separate refresh and pagination state.
///
/// - Author: Stefan Bayne
/// - Since: 2022-11-16
@MainActor
final class NewsFeed: ObservableObject {
    @Published private(set) var posts: [Post] = []
    @Published private(set) var isLoading = false
    @Published private(set) var didFail = false
    @Published private(set) var hasLoaded = false
    @Published private(set) var nextPage: Int?
    @Published private(set) var isLoadingMore = false
    @Published private(set) var didFailLoadingMore = false

    // A refresh invalidates results from older page requests.
    private var refreshRevision = 0
    private var automaticallyRequestedPage: Int?
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func refresh() async {
        guard !isLoading else { return }
        refreshRevision += 1
        isLoading = true
        didFail = false
        isLoadingMore = false
        defer { isLoading = false }

        do {
            let result = try await fetchPage(0)
            try Task.checkCancellation()
            var seen = Set<String>()
            posts = result.hits.filter { seen.insert($0.id).inserted }
            nextPage = result.nextPage
            automaticallyRequestedPage = nil
            didFailLoadingMore = false
            hasLoaded = true
        } catch {
            if !Task.isCancelled {
                didFail = true
            }
        }
    }

    /// Attempts each page once automatically. After failure, the user retries.
    func loadMore(automatically: Bool = false) async {
        guard let nextPage, !isLoading, !isLoadingMore else { return }
        if automatically {
            guard !didFailLoadingMore, automaticallyRequestedPage != nextPage else { return }
        }
        automaticallyRequestedPage = nextPage
        let revision = refreshRevision
        isLoadingMore = true
        didFailLoadingMore = false
        defer {
            if revision == refreshRevision { isLoadingMore = false }
        }

        do {
            let result = try await fetchPage(nextPage)
            try Task.checkCancellation()
            guard revision == refreshRevision else { return }

            var seen = Set(posts.map(\.id))
            posts.append(contentsOf: result.hits.filter { seen.insert($0.id).inserted })
            self.nextPage = result.nextPage
        } catch {
            if revision == refreshRevision && !Task.isCancelled {
                didFailLoadingMore = true
            }
        }
    }

    private func fetchPage(_ page: Int) async throws -> StoryPage {
        var components = URLComponents(string: "https://hn.algolia.com/api/v1/search")!
        components.queryItems = [
            URLQueryItem(name: "tags", value: "front_page"),
            URLQueryItem(name: "page", value: String(page))
        ]
        let (data, response) = try await session.data(from: components.url!)
        guard let response = response as? HTTPURLResponse,
              (200..<300).contains(response.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let result = try JSONDecoder().decode(StoryPage.self, from: data)
        guard result.page == page else { throw URLError(.badServerResponse) }
        return result
    }
}
