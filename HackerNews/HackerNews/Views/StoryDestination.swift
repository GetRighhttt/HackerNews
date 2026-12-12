//
//  StoryDestination.swift
//  HackerNews
//
//  Created by Stefan Bayne on 12/6/26.
//

import SwiftUI

enum StoryDestination: Hashable {
    case article(Post)
    case discussion(Post)
    case comment(storyID: String, commentID: String, title: String)
}

extension View {
    func storyDestinations() -> some View {
        navigationDestination(for: StoryDestination.self) { destination in
            switch destination {
            case .article(let post):
                if post.articleURL != nil {
                    DetailsView(post: post)
                } else {
                    DiscussionView(storyID: post.id, title: post.title, post: post)
                }
            case .discussion(let post):
                DiscussionView(storyID: post.id, title: post.title, post: post)
            case .comment(let storyID, let commentID, let title):
                DiscussionView(storyID: storyID, title: title, initialCommentID: commentID)
            }
        }
    }
}
