//
//  Search.swift
//  HackerNews
//
//  Created by Stefan Bayne on 12/6/26.
//

//
//  Search.swift
//  HackerNews
//

import Combine
import Foundation

enum SearchScope: String, CaseIterable, Sendable {
    case stories
    case comments

    var title: String {
        switch self {
        case .stories: return "Stories"
        case .comments: return "Comments"
        }
    }
}

enum SearchOrder: String, CaseIterable, Sendable {
    case relevance
    case newest

    var title: String {
        switch self {
        case .relevance: return "Relevance"
        case .newest: return "Newest"
        }
    }
}

enum SearchPeriod: String, CaseIterable, Sendable {
    case anytime
    case pastWeek
    case pastMonth

    var title: String {
        switch self {
        case .anytime: return "Any time"
        case .pastWeek: return "Past week"
        case .pastMonth: return "Past month"
        }
    }

    fileprivate func cutoff(from date: Date) -> Int? {
        let days: Int
        switch self {
        case .anytime: return nil
        case .pastWeek: days = 7
        case .pastMonth: days = 30
        }
        return Int(date.timeIntervalSince1970) - days * 86_400
    }
}

struct SearchInput: Equatable {
    var query = ""
    var scope: SearchScope = .stories
    var order: SearchOrder = .relevance
    var period: SearchPeriod = .anytime
}

struct SearchComment {
    let id: String
    let storyID: String
    let storyTitle: String
    let excerpt: String
    let author: String?
}

enum SearchResult: Identifiable {
    case story(Post)
    case comment(SearchComment)

    var id: String {
        switch self {
        case .story(let post): return "story-\(post.id)"
        case .comment(let comment): return "comment-\(comment.id)"
        }
    }
}

struct SearchResults {
    enum Pagination {
        case ready
        case loading
        case failed
    }

    var items: [SearchResult]
    var nextPage: Int?
    var pagination: Pagination = .ready
}

enum SearchScreenState {
    case idle
    case loading
    case results(SearchResults)
    case failed
}

@MainActor
final class SearchViewModel: ObservableObject {
    @Published private(set) var input = SearchInput()
    @Published private(set) var state: SearchScreenState = .idle

    private let client: AlgoliaSearchClient
    private var parameters: SearchParameters?
    private var request: Task<Void, Never>?
    private var requestID: UUID?

    init(session: URLSession = .shared) {
        client = AlgoliaSearchClient(session: session)
    }

    deinit {
        request?.cancel()
    }

    func update<Value: Equatable>(_ keyPath: WritableKeyPath<SearchInput, Value>, to value: Value) {
        guard input[keyPath: keyPath] != value else { return }
        input[keyPath: keyPath] = value
        startSearch(debounce: keyPath == \SearchInput.query)
    }

    func submit() {
        startSearch()
    }

    func loadMore() {
        guard let parameters, request == nil,
              case .results(var results) = state, let nextPage = results.nextPage else { return }
        results.pagination = .loading
        state = .results(results)
        fetch(parameters, page: nextPage, debounce: false)
    }

    private func startSearch(debounce: Bool = false) {
        request?.cancel()
        request = nil
        requestID = nil

        let query = input.query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            parameters = nil
            state = .idle
            return
        }

        let parameters = SearchParameters(query: query, scope: input.scope, order: input.order,
                                          after: input.period.cutoff(from: Date()))
        self.parameters = parameters
        state = .loading
        fetch(parameters, page: 0, debounce: debounce)
    }

    private func fetch(_ parameters: SearchParameters, page: Int, debounce: Bool) {
        let id = UUID()
        requestID = id
        request = Task { [weak self, client] in
            do {
                if debounce { try await Task.sleep(for: .milliseconds(300)) }
                let result = try await client.search(parameters, page: page)
                try Task.checkCancellation()
                self?.receive(result, page: page, requestID: id)
            } catch {
                if !Task.isCancelled { self?.receiveFailure(page: page, requestID: id) }
            }
        }
    }

    private func receive(_ result: SearchPage, page: Int, requestID: UUID) {
        guard self.requestID == requestID else { return }
        request = nil
        self.requestID = nil

        var items: [SearchResult] = []
        if page > 0, case .results(let results) = state { items = results.items }
        var seen = Set(items.map(\.id))
        for match in result.matches {
            let item = makeResult(match)
            if seen.insert(item.id).inserted { items.append(item) }
        }
        state = .results(SearchResults(items: items, nextPage: result.nextPage))
    }

    private func receiveFailure(page: Int, requestID: UUID) {
        guard self.requestID == requestID else { return }
        request = nil
        self.requestID = nil

        if page > 0, case .results(var results) = state {
            results.pagination = .failed
            state = .results(results)
        } else {
            state = .failed
        }
    }

    private func makeResult(_ match: SearchMatch) -> SearchResult {
        switch match {
        case .story(let story):
            return .story(Post(story: story))
        case .comment(let comment):
            return .comment(SearchComment(id: String(comment.id), storyID: String(comment.storyID),
                                          storyTitle: comment.storyTitle ?? "Discussion",
                                          excerpt: comment.text, author: comment.author))
        }
    }
}

private struct SearchParameters: Sendable {
    let query: String
    let scope: SearchScope
    let order: SearchOrder
    let after: Int?
}

private enum SearchMatch: Sendable {
    case story(Story)
    case comment(Comment)

    struct Comment: Sendable {
        let id: Int
        let storyID: Int
        let storyTitle: String?
        let text: String
        let author: String?
    }
}

private struct SearchPage: Sendable {
    let matches: [SearchMatch]
    let nextPage: Int?
}

private struct AlgoliaSearchClient: Sendable {
    let session: URLSession

    func search(_ parameters: SearchParameters, page: Int) async throws -> SearchPage {
        let endpoint = parameters.order == .newest ? "search_by_date" : "search"
        var url = URLComponents()
        url.scheme = "https"
        url.host = "hn.algolia.com"
        url.path = "/api/v1/\(endpoint)"
        url.queryItems = [
            URLQueryItem(name: "query", value: parameters.query),
            URLQueryItem(name: "tags", value: parameters.scope == .stories ? "story" : "comment"),
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "hitsPerPage", value: "20")
        ]
        if let after = parameters.after {
            url.queryItems?.append(URLQueryItem(name: "numericFilters", value: "created_at_i>\(after)"))
        }
        // Algolia treats an unescaped plus as a space in query values.
        url.percentEncodedQuery = url.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let address = url.url else { throw URLError(.badURL) }
        let request = URLRequest(url: address, timeoutInterval: 20)
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse, (200..<300).contains(response.statusCode)
        else { throw URLError(.badServerResponse) }

        let record = try JSONDecoder().decode(AlgoliaPage.self, from: data)
        guard record.page == page, record.nbPages >= 0 else { throw URLError(.badServerResponse) }
        return SearchPage(matches: record.hits.compactMap { $0.match(for: parameters.scope) },
                          nextPage: page + 1 < record.nbPages ? page + 1 : nil)
    }
}

private struct AlgoliaPage: Decodable {
    let hits: [AlgoliaHit]
    let page: Int
    let nbPages: Int
}

private struct AlgoliaHit: Decodable {
    let objectID: String
    let title: String?
    let url: String?
    let points: Int?
    let numComments: Int?
    let createdAt: TimeInterval?
    let commentText: String?
    let storyID: Int?
    let storyTitle: String?
    let author: String?

    private enum CodingKeys: String, CodingKey {
        case objectID, title, url, points, author
        case numComments = "num_comments"
        case createdAt = "created_at_i"
        case commentText = "comment_text"
        case storyID = "story_id"
        case storyTitle = "story_title"
    }

    func match(for scope: SearchScope) -> SearchMatch? {
        guard let id = Int(objectID), id > 0 else { return nil }
        switch scope {
        case .stories:
            guard let title = plainText(title) else { return nil }
            return .story(Story(id: id, title: title, points: points, url: url.flatMap(URL.init(string:)),
                                commentCount: numComments, postedAt: createdAt.map(Date.init(timeIntervalSince1970:))))
        case .comments:
            guard let storyID, storyID > 0, let text = plainText(commentText) else { return nil }
            return .comment(SearchMatch.Comment(id: id, storyID: storyID, storyTitle: plainText(storyTitle),
                                                text: text, author: author))
        }
    }

    private func plainText(_ html: String?) -> String? {
        guard let html else { return nil }
        let text = HackerNewsHTML.plainText(html)
        return text.isEmpty ? nil : text
    }
}
