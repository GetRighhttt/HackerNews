//
//  SavedView.swift
//  HackerNews
//
//  Created by Stefan Bayne on 12/6/26.
//

import SwiftUI

struct SavedView: View {
    @EnvironmentObject private var savedStories: SavedStories
    @State private var path: [StoryDestination] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if savedStories.isUnavailable {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Couldn’t load saved stories.")
                        Button("Try again") { savedStories.load() }
                            .buttonStyle(.bordered)
                    }
                    .padding(.vertical, 12)
                } else if savedStories.posts.isEmpty {
                    Label("Save a story to read it later.", systemImage: "bookmark")
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 12)
                }

                ForEach(savedStories.posts) { post in
                    VStack(alignment: .leading, spacing: 2) {
                        Button {
                            path.append(.article(post))
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(post.source)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                Text(post.title)
                                    .font(.system(.title3, design: .serif, weight: .bold))
                                    .foregroundStyle(.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        HStack {
                            Button {
                                path.append(.discussion(post))
                            } label: {
                                Label("Discussion", systemImage: "bubble.left")
                                    .frame(minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Spacer()
                            SavedStoryButton(post: post)
                                .buttonStyle(.plain)
                        }
                        .font(.subheadline)
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Saved")
            .storyDestinations()
        }
    }
}

struct SavedStoryButton: View {
    let post: Post
    @EnvironmentObject private var savedStories: SavedStories

    var body: some View {
        let isSaved = savedStories.contains(post.id)
        Button {
            savedStories.toggle(post)
        } label: {
            Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(isSaved ? "Remove from Saved" : "Save story")
    }
}
