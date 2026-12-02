//
//  Network.swift
//  HackerNews
//

import Foundation
import Combine

@MainActor
final class NewsFeed: ObservableObject {
    @Published private(set) var posts: [Post] = []
    @Published private(set) var isLoading = false
    @Published private(set) var didFail = false
    @Published private(set) var hasLoaded = false

    func refresh() async {
        guard !isLoading else { return }
        let endpoint = URL(string: "https://hn.algolia.com/api/v1/search?tags=front_page")!

        isLoading = true
        didFail = false
        defer { isLoading = false }

        do {
            let (data, response) = try await URLSession.shared.data(from: endpoint)
            guard let response = response as? HTTPURLResponse,
                  (200..<300).contains(response.statusCode) else {
                throw URLError(.badServerResponse)
            }
            posts = try JSONDecoder().decode(Results.self, from: data).hits
            hasLoaded = true
        } catch {
            if !Task.isCancelled {
                didFail = true
            }
        }
    }
}
