//
//  PostData.swift
//  HackerNews
//
//  Created by Stefan Bayne on 11/16/22.
//

//
//  PostData.swift
//  HackerNews
//

import Foundation

/// An item returned by the Hacker News Firebase API.
struct HackerNewsItem: Decodable {
    let id: Int
    let type: String?
    let deleted: Bool?
    let dead: Bool?
    let title: String?
    let score: Int?
    let url: String?
    let descendants: Int?
    let time: TimeInterval?

    var story: Story? {
        guard deleted != true, dead != true,
              type == "story" || type == "job" || type == "poll",
              let title
        else { return nil }
        let plainTitle = HackerNewsHTML.plainText(title)
        guard !plainTitle.isEmpty else { return nil }

        return Story(
            id: id,
            title: plainTitle,
            points: type == "job" ? nil : score,
            url: url.flatMap { URL(string: $0) },
            commentCount: descendants,
            postedAt: time.map(Date.init(timeIntervalSince1970:))
        )
    }
}

/// A public ranked item with the data the reader needs.
struct Story: Sendable {
    let id: Int
    let title: String
    let points: Int?
    let url: URL?
    let commentCount: Int?
    let postedAt: Date?

    init(id: Int, title: String, points: Int?, url: URL?, commentCount: Int?, postedAt: Date? = nil) {
        self.id = id
        self.title = title
        self.points = points
        self.url = url
        self.commentCount = commentCount
        self.postedAt = postedAt
    }
}

/// The display data and destinations for one feed row.
struct Post: Hashable, Identifiable {
    let id: String
    let title: String
    let points: Int?
    let numComments: Int?
    let articleURL: URL?
    let discussionURL: URL
    let source: String
    let postedAt: Date?

    init(story: Story) {
        id = String(story.id)
        title = story.title
        points = story.points
        numComments = story.commentCount
        postedAt = story.postedAt
        discussionURL = URL(string: "https://news.ycombinator.com/item?id=\(story.id)")!

        if let url = story.url, url.scheme?.lowercased() == "https",
           let host = url.host, !host.isEmpty {
            articleURL = url
            source = host.replacingOccurrences(of: "^www\\.", with: "", options: .regularExpression)
        } else {
            articleURL = nil
            source = "Hacker News discussion"
        }
    }
}
