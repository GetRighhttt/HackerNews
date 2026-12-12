//
//  Network.swift
//  HackerNews
//
//  Created by Stefan Bayne on 11/16/22.
//

//
//  Network.swift
//  HackerNews
//

import Combine
import Foundation

enum FeedSection: CaseIterable, Hashable, Sendable {
    case frontPage
    case latest
    case ask
    case show
    case best
    case jobs

    var title: String {
        switch self {
        case .frontPage: return "Front page"
        case .latest: return "Latest"
        case .ask: return "Ask HN"
        case .show: return "Show HN"
        case .best: return "Best"
        case .jobs: return "Jobs"
        }
    }
}

struct FeedScreenState {
    var posts: [Post] = []
    var isLoading = false
    var didFail = false
    var hasLoaded = false
    var nextPage: Int?
    var isLoadingMore = false
    var didFailLoadingMore = false
}

/// Loads one feed at a time and keeps each section's last successful results.
@MainActor
final class NewsFeed: ObservableObject {
    @Published private(set) var section: FeedSection = .frontPage
    @Published private var feeds: [FeedSection: SectionState] = [:]

    var screen: FeedScreenState { feeds[section]?.screen ?? FeedScreenState() }
    var posts: [Post] { screen.posts }
    var isLoading: Bool { screen.isLoading }
    var didFail: Bool { screen.didFail }
    var hasLoaded: Bool { screen.hasLoaded }
    var nextPage: Int? { screen.nextPage }
    var isLoadingMore: Bool { screen.isLoadingMore }
    var didFailLoadingMore: Bool { screen.didFailLoadingMore }

    private struct SectionState {
        var screen = FeedScreenState()
        var rankedIDs: [Int] = []
    }

    private struct Request {
        let id: UUID
        let task: Task<Void, Never>
    }

    private static let pageSize = 20
    private let client: HackerNewsClient
    private let cache: FrontPageCache
    private var refreshRequest: Request?
    private var pageRequest: Request?

    init(session: URLSession = .shared, defaults: UserDefaults = .standard) {
        client = HackerNewsClient(session: session)
        cache = FrontPageCache(defaults: defaults)
        feeds[.frontPage] = SectionState(screen: FeedScreenState(posts: cache.stories().map(Post.init(story:))))
    }

    func select(_ section: FeedSection) async {
        if self.section != section {
            cancelRequests()
            self.section = section
        }
        if !hasLoaded { await refresh() }
    }

    func refresh() async {
        guard refreshRequest == nil else { return }
        let section = section
        let id = UUID()
        feeds[section, default: SectionState()].screen.isLoading = true
        feeds[section, default: SectionState()].screen.didFail = false

        let task = Task { await refresh(section, requestID: id) }
        refreshRequest = Request(id: id, task: task)
        await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
    }

    func loadMore(automatically: Bool = false) async {
        guard let nextPage, refreshRequest == nil, pageRequest == nil else { return }
        guard !automatically || !didFailLoadingMore else { return }

        let section = section
        let id = UUID()
        let rankedIDs = feeds[section]?.rankedIDs ?? []
        feeds[section, default: SectionState()].screen.isLoadingMore = true
        feeds[section, default: SectionState()].screen.didFailLoadingMore = false

        let task = Task { await loadMore(nextPage, rankedIDs: rankedIDs, section: section, requestID: id) }
        pageRequest = Request(id: id, task: task)
        await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
    }

    private func cancelRequests() {
        refreshRequest?.task.cancel()
        pageRequest?.task.cancel()
        refreshRequest = nil
        pageRequest = nil
        if var current = feeds[section] {
            current.screen.isLoading = false
            current.screen.isLoadingMore = false
            feeds[section] = current
        }
    }

    private func refresh(_ section: FeedSection, requestID: UUID) async {
        defer {
            if refreshRequest?.id == requestID {
                refreshRequest = nil
                feeds[section, default: SectionState()].screen.isLoading = false
            }
        }
        do {
            let rankedIDs = try await client.rankedIDs(for: section)
            let page = try await fetchPage(0, rankedIDs: rankedIDs)
            try Task.checkCancellation()
            guard refreshRequest?.id == requestID else { return }

            // The old page can still finish if this refresh fails.
            pageRequest?.task.cancel()
            pageRequest = nil
            if section == .frontPage { cache.store(page.stories) }
            feeds[section] = SectionState(
                screen: FeedScreenState(
                    posts: page.stories.map(Post.init(story:)),
                    hasLoaded: true,
                    nextPage: page.nextPage
                ),
                rankedIDs: rankedIDs
            )
        } catch {
            if refreshRequest?.id == requestID && !Task.isCancelled {
                feeds[section, default: SectionState()].screen.didFail = true
            }
        }
    }

    private func loadMore(_ page: Int, rankedIDs: [Int], section: FeedSection, requestID: UUID) async {
        defer {
            if pageRequest?.id == requestID {
                pageRequest = nil
                feeds[section, default: SectionState()].screen.isLoadingMore = false
            }
        }
        do {
            let result = try await fetchPage(page, rankedIDs: rankedIDs)
            try Task.checkCancellation()
            guard pageRequest?.id == requestID, var feed = feeds[section] else { return }

            feed.screen.posts.append(contentsOf: result.stories.map(Post.init(story:)))
            feed.screen.nextPage = result.nextPage
            feeds[section] = feed
        } catch {
            if pageRequest?.id == requestID && !Task.isCancelled {
                feeds[section, default: SectionState()].screen.didFailLoadingMore = true
            }
        }
    }

    private func fetchPage(_ page: Int, rankedIDs: [Int]) async throws -> (stories: [Story], nextPage: Int?) {
        var currentPage = page
        while currentPage * Self.pageSize < rankedIDs.count {
            try Task.checkCancellation()
            let start = currentPage * Self.pageSize
            let end = min(start + Self.pageSize, rankedIDs.count)
            let ids = rankedIDs[start..<end]
            let stories = try await client.stories(for: ids)
            let ordered = ids.compactMap { stories[$0] }
            if !ordered.isEmpty {
                return (ordered, end < rankedIDs.count ? currentPage + 1 : nil)
            }
            currentPage += 1
        }
        return ([], nil)
    }
}

struct HackerNewsClient: Sendable {
    private static let baseURL = URL(string: "https://hacker-news.firebaseio.com/v0")!
    let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func rankedIDs(for section: FeedSection) async throws -> [Int] {
        let endpoint: String
        switch section {
        case .frontPage: endpoint = "topstories"
        case .latest: endpoint = "newstories"
        case .ask: endpoint = "askstories"
        case .show: endpoint = "showstories"
        case .best: endpoint = "beststories"
        case .jobs: endpoint = "jobstories"
        }
        let (data, status) = try await response(for: "\(endpoint).json")
        guard (200..<300).contains(status) else { throw URLError(.badServerResponse) }
        let ids = try JSONDecoder().decode([Int].self, from: data)
        var seen = Set<Int>()
        let uniqueIDs = ids.filter { $0 > 0 && seen.insert($0).inserted }
        // The public home page displays the first 30 ranked items.
        return section == .frontPage ? Array(uniqueIDs.prefix(30)) : uniqueIDs
    }

    func stories(for ids: ArraySlice<Int>) async throws -> [Int: Story] {
        try await withThrowingTaskGroup(of: Story?.self) { group in
            for id in ids {
                group.addTask { try await story(id: id) }
            }

            var stories: [Int: Story] = [:]
            for try await result in group {
                if let result { stories[result.id] = result }
            }
            return stories
        }
    }

    func itemResponse(id: Int) async throws -> Data? {
        let (data, status) = try await response(for: "item/\(id).json")
        if status == 404 { return nil }
        guard (200..<300).contains(status) else { throw URLError(.badServerResponse) }
        return data
    }

    private func story(id: Int) async throws -> Story? {
        guard let data = try await itemResponse(id: id),
              let record = try JSONDecoder().decode(HackerNewsItem?.self, from: data)
        else { return nil }
        guard record.id == id else { throw URLError(.badServerResponse) }
        return record.story
    }

    private func response(for path: String) async throws -> (Data, Int) {
        let url = Self.baseURL.appendingPathComponent(path)
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        return (data, response.statusCode)
    }
}

private struct FrontPageCache {
    private static let key = "frontPageCache.v1"
    let defaults: UserDefaults

    private struct Record: Codable {
        let id: Int
        let title: String
        let points: Int?
        let url: URL?
        let commentCount: Int?
        let postedAt: Date?

        init(story: Story) {
            id = story.id
            title = story.title
            points = story.points
            url = story.url
            commentCount = story.commentCount
            postedAt = story.postedAt
        }

        var story: Story {
            Story(id: id, title: title, points: points, url: url, commentCount: commentCount, postedAt: postedAt)
        }
    }

    func stories() -> [Story] {
        guard let data = defaults.data(forKey: Self.key),
              let records = try? JSONDecoder().decode([Record].self, from: data)
        else { return [] }
        return records.map(\.story)
    }

    func store(_ stories: [Story]) {
        guard let data = try? JSONEncoder().encode(stories.map(Record.init(story:))) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
