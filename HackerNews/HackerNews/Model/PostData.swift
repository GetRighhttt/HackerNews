//
//  PostData.swift
//  HackerNews
//

import Foundation

/// Decodes one Algolia results page and identifies the next page when available.
///
/// - Author: Stefan Bayne
/// - Since: 2022-11-16
struct StoryPage: Decodable {
    let hits: [Post]
    let page: Int
    let nbPages: Int

    var nextPage: Int? {
        page + 1 < nbPages ? page + 1 : nil
    }
}

/// Adapts an Algolia hit to the reader, including its article and discussion destinations.
struct Post: Decodable, Hashable, Identifiable {
    let objectID: String
    let points: Int
    let title: String
    let url: String?
    let numComments: Int?

    var id: String { objectID }

    var articleURL: URL? {
        guard let url, let article = URL(string: url),
              let host = article.host, !host.isEmpty,
              article.scheme == "https" || article.scheme == "http"
        else { return nil }
        return article
    }

    var discussionURL: URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "news.ycombinator.com"
        components.path = "/item"
        components.queryItems = [URLQueryItem(name: "id", value: objectID)]
        return components.url ?? URL(string: "https://news.ycombinator.com")!
    }

    var source: String {
        articleURL?.host?.replacingOccurrences(of: "^www\\.", with: "", options: .regularExpression)
            ?? "Hacker News discussion"
    }

    private enum CodingKeys: String, CodingKey {
        case objectID, points, title, url
        case numComments = "num_comments"
    }
}
