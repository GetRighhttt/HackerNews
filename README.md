# Hacker News

<img src="HackerNews/HackerNews/Assets.xcassets/AppIcon.appiconset/HackerNewsIcon.png" width="96" height="96" alt="Hacker News app icon, an orange folded page on a charcoal background">

A SwiftUI reader for the public Hacker News front page. Scroll to load more stories or pull down to refresh. Tap a headline to read the article or its comment count to open the discussion.

## Revisiting the app

I built this project in 2022 to practice SwiftUI lists, networking, and animation. The original app used a demo login and a list of titles and scores. When I came back to it, I wanted to get from launch to a story faster. The app now opens the public front page after a brief splash.

| Before the redesign | After the redesign |
| :---: | :---: |
| <img src="docs/screenshots/feed-before.png" width="280" alt="Original Hacker News feed with scores beside the headlines"> | <img src="docs/screenshots/feed-after.png" width="280" alt="Redesigned Hacker News front page with a larger lead story and source, points, and comment counts"> |

I gave the lead story its own panel and put the source above each headline so I can see where a link goes before opening it. The folded-page app icon uses the same orange and charcoal as the masthead. See the [front page in dark mode](docs/screenshots/feed-dark.png).

Articles and discussions open in the app with loading and retry states. When a post has no external article, its headline opens the discussion too. The reading screen can also open the page in a browser. [Discussion screenshot](docs/screenshots/discussion.png)

## Run locally

Open `HackerNews/HackerNews.xcodeproj` in Xcode and run the `HackerNews` scheme. The app fetches the public front page from the [Hacker News Search API](https://hn.algolia.com/api).

## Original demos

- [Demo 1](https://user-images.githubusercontent.com/105057858/202319987-008da3e4-a6a3-4aaa-9def-4623b5344dfb.mov)
- [Demo 2](https://user-images.githubusercontent.com/105057858/202320182-8816924b-e883-4b19-8d7c-3001c4d77de3.mov)
