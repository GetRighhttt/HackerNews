# Hacker News

![Hacker News artwork with an orange paper airplane on ivory newsprint](docs/readme-header.jpg)

<img src="HackerNews/HackerNews/Assets.xcassets/AppIcon.appiconset/HackerNewsIcon.png" width="96" height="96" alt="Hacker News app icon, an orange folded page on a charcoal background">

A SwiftUI reader for Hacker News. Browse ranked stories or switch to Latest, save stories for later, and search stories and comments. Tap a headline to read the article or its comment count to open the discussion.

## Screenshots

| Front page | Latest |
| :---: | :---: |
| <img src="docs/screenshots/feed-after.png" width="265" alt="Ranked Hacker News front page with a lead story and quick actions for comments and bookmarks"> | <img src="docs/screenshots/feed-latest.png" width="265" alt="Latest Hacker News stories with relative timestamps"> |

| Discussion | Saved | Search |
| :---: | :---: | :---: |
| <img src="docs/screenshots/discussion.png" width="225" alt="Native discussion with the story title and expandable replies"> | <img src="docs/screenshots/saved.png" width="225" alt="Saved tab with two bookmarked stories and links to their discussions"> | <img src="docs/screenshots/search.png" width="225" alt="Search results for SwiftUI, with Stories and Comments choices and sort and date filters"> |

## Revisiting the app

I built this project in 2022 to practice SwiftUI lists, networking, and animation. The original app used a demo login and a list of titles and scores. When I came back to it, I wanted to get from launch to a story faster. The app opens the public feed directly and shows the last loaded front page while it refreshes.

I gave the lead story its own panel and put the source above each headline so I can see where a link goes before opening it. The folded-page app icon uses the same orange and charcoal as the masthead. [Original feed screenshot](docs/screenshots/feed-before.png)

HTTPS articles open in the web reader. Stories without an in-app article open their native discussion, where replies expand on demand. Open Hacker News in the browser to vote or reply. Saved keeps story details on the device so the list works offline. Articles and fresh comments still use the network.

## Run locally

Open `HackerNews/HackerNews.xcodeproj` in Xcode and run the `HackerNews` scheme on an iPhone or iPad running iOS 16.1 or later. Feeds and discussions use the [official Hacker News API](https://github.com/HackerNews/API). Search uses the [Algolia Hacker News index](https://hn.algolia.com/api). The app needs no API key or login.

## Architecture

`NewsFeed` loads each feed’s ordered IDs and fetches story details in batches. A successful refresh replaces that feed’s list of IDs. A failed refresh leaves the previous list available. Discussion and search load data as readers need it, and `WebView` loads publisher pages with WebKit.

## Original demos

- [Demo 1](https://user-images.githubusercontent.com/105057858/202319987-008da3e4-a6a3-4aaa-9def-4623b5344dfb.mov)
- [Demo 2](https://user-images.githubusercontent.com/105057858/202320182-8816924b-e883-4b19-8d7c-3001c4d77de3.mov)
