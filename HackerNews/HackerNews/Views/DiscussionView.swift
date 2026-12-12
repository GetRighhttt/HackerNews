//
//  DiscussionView.swift
//  HackerNews
//
//  Created by Stefan Bayne on 12/6/26.
//

import SwiftUI

@MainActor
struct DiscussionView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @StateObject private var viewModel: DiscussionViewModel

    private let post: Post?
    private let browserURL: URL

    init(storyID: String, title: String, initialCommentID: String? = nil, post: Post? = nil) {
        self.post = post
        let itemID = initialCommentID.flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
            ?? Int(storyID).flatMap { $0 > 0 ? $0 : nil }
        browserURL = itemID.flatMap { URL(string: "https://news.ycombinator.com/item?id=\($0)") }
            ?? URL(string: "https://news.ycombinator.com/")!
        _viewModel = StateObject(wrappedValue: DiscussionViewModel(storyID: storyID, title: title,
                                                                 initialCommentID: initialCommentID))
    }

    var body: some View {
        Group {
            switch viewModel.state {
            case .loading:
                ProgressView("Loading discussion")
            case .failed:
                status("Couldn’t load the discussion.", canRetry: true)
            case .unavailable:
                status("This discussion is unavailable.", canRetry: false)
            case .ready(let content):
                discussion(content)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
        .navigationTitle("Discussion")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(false)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if let post {
                    SavedStoryButton(post: post)
                }
                Link(destination: browserURL) {
                    Label("Open on Hacker News", systemImage: "safari")
                }
            }
        }
        .task { viewModel.start() }
        .onDisappear { viewModel.stop() }
    }

    private func discussion(_ content: DiscussionContent) -> some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(content.title)
                        .font(.system(.title2, design: .serif, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                    message(content.story)
                    if let post, post.articleURL != nil {
                        NavigationLink(value: StoryDestination.article(post)) {
                            Label("Read article", systemImage: "doc.text")
                        }
                        .frame(minHeight: 44)
                    }
                }
                .padding(.vertical, 8)
            }

            focusedComment(content.focus)

            Section("Replies") {
                if content.hasReplies {
                    ForEach(content.replies) { reply in
                        replyRow(reply)
                    }
                } else {
                    Text("No replies yet.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.plain)
        .frame(maxWidth: 720)
    }

    @ViewBuilder
    private func focusedComment(_ focus: DiscussionContent.Focus) -> some View {
        switch focus {
        case .none:
            EmptyView()
        case .loading:
            Section("Comment from search") { ProgressView("Loading comment") }
        case .unavailable:
            Section("Comment from search") { Text("This comment is unavailable.") }
        case .failed:
            Section("Comment from search") {
                VStack(alignment: .leading) {
                    Text("Couldn’t load the comment.")
                    Button("Try again", action: viewModel.loadFocusedComment)
                        .frame(minHeight: 44)
                }
            }
        case .comment(let comment, let parent):
            Section("Comment from search") {
                message(comment)
                if let parent {
                    DisclosureGroup(parent.author.map { "In reply to \($0)" } ?? "Parent comment") {
                        message(parent)
                            .padding(.vertical, 8)
                    }
                }
            }
        }
    }

    private func replyRow(_ reply: DiscussionRow) -> some View {
        let depth = min(reply.depth, dynamicTypeSize.isAccessibilitySize ? 2 : 4)

        return VStack(alignment: .leading, spacing: 4) {
            switch (reply.id, reply.content) {
            case (.comment(let id), .comment(let comment, let replyCount, let isExpanded)):
                message(comment)
                if replyCount > 0 {
                    Button {
                        viewModel.toggleReplies(to: id)
                    } label: {
                        Label(replyToggleTitle(replyCount, isExpanded: isExpanded),
                              systemImage: isExpanded ? "chevron.down" : "chevron.right")
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.borderless)
                }
            case (_, .unavailable):
                Text("Comment unavailable").foregroundStyle(.secondary)
            case (_, .failed):
                Text("Couldn’t load this comment.").foregroundStyle(.secondary)
            case (_, .loading):
                ProgressView("Loading replies")
            case (.controls(let id), .loadMore):
                Button("Load more replies") { viewModel.loadReplies(to: id) }
                    .frame(minHeight: 44)
            case (.controls(let id), .retry):
                Button("Retry replies") { viewModel.loadReplies(to: id) }
                    .frame(minHeight: 44)
            default:
                EmptyView()
            }
        }
        .padding(.leading, depth > 0 ? 9 : 0)
        .background(alignment: .leading) {
            if depth > 0 { Rectangle().fill(Color.secondary.opacity(0.35)).frame(width: 1) }
        }
        .padding(.leading, CGFloat(depth) * 10)
        .padding(.vertical, 5)
    }

    @ViewBuilder
    private func message(_ message: DiscussionMessage) -> some View {
        if message.isUnavailable {
            Text("Item unavailable").foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                if let author = message.author {
                    Text(author)
                        .font(.subheadline.weight(.semibold))
                }
                if let date = message.date {
                    Text(date, style: .relative)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let body = message.body {
                    Text(body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
            }
        }
    }

    private func status(_ message: String, canRetry: Bool) -> some View {
        VStack(spacing: 12) {
            Text(message)
            if canRetry {
                Button("Try again", action: viewModel.start)
                    .buttonStyle(.bordered)
            }
            Link("Open on Hacker News", destination: browserURL)
        }
        .padding(24)
    }

    private func replyToggleTitle(_ count: Int, isExpanded: Bool) -> String {
        if isExpanded { return "Hide replies" }
        return count == 1 ? "Show 1 reply" : "Show \(count) replies"
    }
}
