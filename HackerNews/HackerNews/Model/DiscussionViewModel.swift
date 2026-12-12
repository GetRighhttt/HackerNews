//
//  DiscussionViewModel.swift
//  HackerNews
//
//  Created by Stefan Bayne on 12/6/26.
//

import Combine
import Foundation

struct DiscussionMessage {
    let author: String?
    let date: Date?
    let body: AttributedString?
    let isUnavailable: Bool
}

struct DiscussionRow: Identifiable {
    enum ID: Hashable {
        case comment(Int)
        case controls(Int)
    }

    enum Content {
        case comment(DiscussionMessage, replyCount: Int, isExpanded: Bool)
        case unavailable
        case failed
        case loading
        case loadMore
        case retry
    }

    let id: ID
    let depth: Int
    let content: Content
}

struct DiscussionContent {
    let title: String
    let story: DiscussionMessage
    let focus: Focus
    let replies: [DiscussionRow]
    let hasReplies: Bool

    enum Focus {
        case none
        case loading
        case unavailable
        case failed
        case comment(DiscussionMessage, parent: DiscussionMessage?)
    }
}

@MainActor
final class DiscussionViewModel: ObservableObject {
    enum State {
        case loading
        case failed
        case unavailable
        case ready(DiscussionContent)
    }

    @Published private(set) var state = State.loading

    private struct Branch {
        let ids: [Int]
        var isExpanded = false
        var loadedCount = 0
        var failedIDs = Set<Int>()
        var isLoading = false
    }

    private struct Comment {
        let message: DiscussionMessage
        let replyCount: Int
    }

    private let storyID: Int?
    private let fallbackTitle: String
    private let initialCommentID: Int?
    private let client: DiscussionClient
    private let batchSize = 12

    private var story: (title: String, message: DiscussionMessage)?
    private var focus: DiscussionContent.Focus
    private var branches: [Int: Branch] = [:]
    private var comments: [Int: Comment] = [:]
    private var storyRequest: Task<Void, Never>?
    private var focusRequest: Task<Void, Never>?
    private var replyRequests: [Int: Task<Void, Never>] = [:]

    init(storyID: String, title: String, initialCommentID: String?, client: DiscussionClient = DiscussionClient()) {
        self.storyID = Int(storyID).flatMap { $0 > 0 ? $0 : nil }
        fallbackTitle = title
        self.initialCommentID = initialCommentID.flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
        focus = initialCommentID == nil ? .none : .loading
        self.client = client
    }

    func start() {
        guard let storyID else {
            state = .unavailable
            return
        }
        if case .loading = focus { loadFocusedComment() }
        if story != nil {
            if branches[storyID]?.loadedCount == 0 { loadReplies(to: storyID) }
            return
        }
        guard storyRequest == nil else { return }

        state = .loading
        storyRequest = Task { [weak self, client] in
            do {
                let item = try await client.item(id: storyID)
                guard !Task.isCancelled, let self else { return }
                storyRequest = nil
                guard let item, !item.isComment else {
                    state = .unavailable
                    return
                }
                let title = item.titleHTML.map(HackerNewsHTML.plainText)
                story = ((title?.isEmpty == false ? title : nil) ?? fallbackTitle, message(for: item))
                branches[storyID] = Branch(ids: item.replyIDs, isExpanded: true)
                loadReplies(to: storyID)
                publish()
            } catch {
                guard !Task.isCancelled, let self else { return }
                storyRequest = nil
                state = .failed
            }
        }
    }

    func stop() {
        storyRequest?.cancel()
        focusRequest?.cancel()
        storyRequest = nil
        focusRequest = nil
        for (id, request) in replyRequests {
            request.cancel()
            branches[id]?.isLoading = false
        }
        replyRequests.removeAll()
        publish()
    }

    func loadFocusedComment() {
        guard focusRequest == nil else { return }
        guard let initialCommentID else {
            if case .loading = focus { focus = .unavailable }
            publish()
            return
        }

        focus = .loading
        publish()
        focusRequest = Task { [weak self, client] in
            do {
                let item = try await client.item(id: initialCommentID)
                guard !Task.isCancelled, let self else { return }
                guard let item, item.isComment, !item.isUnavailable else {
                    focusRequest = nil
                    focus = .unavailable
                    publish()
                    return
                }

                let comment = message(for: item)
                focus = .comment(comment, parent: nil)
                publish()
                if let parentID = item.parentID, parentID != storyID,
                   let parent = try? await client.item(id: parentID), parent.isComment, !parent.isUnavailable {
                    guard !Task.isCancelled else { return }
                    focus = .comment(comment, parent: message(for: parent))
                    publish()
                }
                guard !Task.isCancelled else { return }
                focusRequest = nil
            } catch {
                guard !Task.isCancelled, let self else { return }
                focusRequest = nil
                focus = .failed
                publish()
            }
        }
    }

    func toggleReplies(to id: Int) {
        guard let branch = branches[id] else { return }
        branches[id]?.isExpanded.toggle()
        if !branch.isExpanded, branch.loadedCount == 0 { loadReplies(to: id) }
        publish()
    }

    func loadReplies(to id: Int) {
        guard var branch = branches[id], !branch.isLoading else { return }
        let isRetry = !branch.failedIDs.isEmpty
        let ids = isRetry
            ? branch.ids.prefix(branch.loadedCount).filter { branch.failedIDs.contains($0) }
            : Array(branch.ids.dropFirst(branch.loadedCount).prefix(batchSize))
        guard !ids.isEmpty else { return }
        branch.isLoading = true
        branches[id] = branch
        publish()

        replyRequests[id] = Task { [weak self, client] in
            let results = await client.replies(ids: ids, parentID: id)
            guard !Task.isCancelled, let self else { return }
            replyRequests[id] = nil
            branches[id]?.isLoading = false
            if !isRetry { branches[id]?.loadedCount += ids.count }
            for (replyID, result) in results {
                switch result {
                case .failed:
                    branches[id]?.failedIDs.insert(replyID)
                case .unavailable:
                    branches[id]?.failedIDs.remove(replyID)
                case .item(let item):
                    branches[id]?.failedIDs.remove(replyID)
                    comments[replyID] = Comment(message: message(for: item), replyCount: item.replyIDs.count)
                    if branches[replyID] == nil { branches[replyID] = Branch(ids: item.replyIDs) }
                }
            }
            publish()
        }
    }

    private func publish() {
        guard let story, let storyID else { return }
        var visited: Set<Int> = [storyID]
        var rows: [DiscussionRow] = []
        appendReplies(to: storyID, depth: 0, visited: &visited, rows: &rows)
        let hasReplies = branches[storyID]?.ids.isEmpty == false
        state = .ready(DiscussionContent(title: story.title, story: story.message,
                                         focus: focus, replies: rows, hasReplies: hasReplies))
    }

    private func appendReplies(to id: Int, depth: Int, visited: inout Set<Int>, rows: inout [DiscussionRow]) {
        guard let branch = branches[id], branch.isExpanded else { return }
        for replyID in branch.ids.prefix(branch.loadedCount) where visited.insert(replyID).inserted {
            let content: DiscussionRow.Content
            if let comment = comments[replyID] {
                content = .comment(comment.message, replyCount: comment.replyCount,
                                   isExpanded: branches[replyID]?.isExpanded == true)
            } else {
                content = branch.failedIDs.contains(replyID) ? .failed : .unavailable
            }
            rows.append(DiscussionRow(id: .comment(replyID), depth: depth, content: content))
            appendReplies(to: replyID, depth: depth + 1, visited: &visited, rows: &rows)
        }

        if branch.isLoading {
            rows.append(DiscussionRow(id: .controls(id), depth: depth, content: .loading))
        } else if !branch.failedIDs.isEmpty {
            rows.append(DiscussionRow(id: .controls(id), depth: depth, content: .retry))
        } else if branch.loadedCount < branch.ids.count {
            rows.append(DiscussionRow(id: .controls(id), depth: depth, content: .loadMore))
        }
    }

    private func message(for item: DiscussionItem) -> DiscussionMessage {
        let body = item.bodyHTML.map(HackerNewsHTML.attributedText)
        return DiscussionMessage(author: item.author, date: item.date,
                                 body: body?.characters.isEmpty == false ? body : nil,
                                 isUnavailable: item.isUnavailable)
    }
}
