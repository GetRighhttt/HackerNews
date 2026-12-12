//
//  DiscussionData.swift
//  HackerNews
//
//  Created by Stefan Bayne on 12/6/26.
//

import Foundation

private struct DiscussionRecord: Decodable {
    let id: Int
    let type: String?
    let parent: Int?
    let by: String?
    let time: TimeInterval?
    let title: String?
    let text: String?
    let kids: [Int]?
    let deleted: Bool?
    let dead: Bool?

    var item: DiscussionItem {
        let isUnavailable = deleted == true || dead == true
        var seen = Set<Int>()
        let replies = (kids ?? []).filter { $0 > 0 && $0 != id && seen.insert($0).inserted }
        return DiscussionItem(id: id, isComment: type == "comment" || parent != nil,
                              isUnavailable: isUnavailable, parentID: parent,
                              author: isUnavailable ? nil : by,
                              date: time.map(Date.init(timeIntervalSince1970:)),
                              titleHTML: isUnavailable ? nil : title,
                              bodyHTML: isUnavailable ? nil : text, replyIDs: replies)
    }
}

struct DiscussionItem: Sendable {
    let id: Int
    let isComment: Bool
    let isUnavailable: Bool
    let parentID: Int?
    let author: String?
    let date: Date?
    let titleHTML: String?
    let bodyHTML: String?
    let replyIDs: [Int]
}

struct DiscussionClient: Sendable {
    enum Reply: Sendable {
        case item(DiscussionItem)
        case unavailable
        case failed
    }

    let client: HackerNewsClient

    init(client: HackerNewsClient = HackerNewsClient()) {
        self.client = client
    }

    func item(id: Int) async throws -> DiscussionItem? {
        guard let data = try await client.itemResponse(id: id),
              let record = try JSONDecoder().decode(DiscussionRecord?.self, from: data) else { return nil }
        guard record.id == id else { throw URLError(.badServerResponse) }
        return record.item
    }

    func replies(ids: [Int], parentID: Int) async -> [Int: Reply] {
        await withTaskGroup(of: (Int, Reply).self) { group in
            for id in ids {
                group.addTask {
                    do {
                        guard let item = try await item(id: id) else { return (id, .unavailable) }
                        // Deleted records can omit their parent while keeping their reply IDs.
                        guard (item.parentID == parentID && item.isComment)
                            || (item.parentID == nil && item.isUnavailable) else { return (id, .unavailable) }
                        return (id, .item(item))
                    } catch {
                        return (id, .failed)
                    }
                }
            }

            var replies: [Int: Reply] = [:]
            for await (id, reply) in group { replies[id] = reply }
            return replies
        }
    }
}
