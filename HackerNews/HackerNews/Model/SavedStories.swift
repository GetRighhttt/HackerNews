//
//  SavedStories.swift
//  HackerNews
//
//  Created by Stefan Bayne on 12/6/26.
//

import Combine
import Foundation

@MainActor
final class SavedStories: ObservableObject {
    @Published private(set) var posts: [Post] = []
    @Published private(set) var didFail = false
    @Published private(set) var isUnavailable = false

    private let store: SavedStoryStore
    private var stories: [Story]?

    init(fileURL: URL = SavedStoryStore.defaultURL) {
        store = SavedStoryStore(fileURL: fileURL)
        load()
    }

    func contains(_ id: String) -> Bool {
        posts.contains { $0.id == id }
    }

    func toggle(_ post: Post) {
        guard let id = Int(post.id), id > 0 else { return }
        if stories == nil { load() }
        guard var updated = stories else {
            didFail = true
            return
        }

        if let index = updated.firstIndex(where: { $0.id == id }) {
            updated.remove(at: index)
        } else {
            updated.insert(Story(id: id, title: post.title, points: post.points,
                                 url: post.articleURL, commentCount: post.numComments,
                                 postedAt: post.postedAt), at: 0)
        }

        do {
            try store.save(updated)
            show(updated)
        } catch {
            didFail = true
        }
    }

    func dismissError() {
        didFail = false
    }

    func load() {
        do {
            show(try store.load())
        } catch {
            isUnavailable = true
        }
    }

    private func show(_ stories: [Story]) {
        self.stories = stories
        posts = stories.map(Post.init(story:))
        didFail = false
        isUnavailable = false
    }
}

private struct SavedStoryStore {
    static var defaultURL: URL {
        URL.applicationSupportDirectory
            .appendingPathComponent("HackerNews", isDirectory: true)
            .appendingPathComponent("SavedStories.json")
    }

    let fileURL: URL

    func load() throws -> [Story] {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return []
        }
        return try JSONDecoder().decode([SavedStoryRecord].self, from: data).map(\.story)
    }

    func save(_ stories: [Story]) throws {
        let data = try JSONEncoder().encode(stories.map(SavedStoryRecord.init(story:)))
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }
}

private struct SavedStoryRecord: Codable {
    let id: Int
    let title: String
    let points: Int?
    let articleURL: URL?
    let commentCount: Int?
    let postedAt: Date?

    init(story: Story) {
        id = story.id
        title = story.title
        points = story.points
        articleURL = story.url
        commentCount = story.commentCount
        postedAt = story.postedAt
    }

    var story: Story {
        Story(id: id, title: title, points: points, url: articleURL,
              commentCount: commentCount, postedAt: postedAt)
    }
}
