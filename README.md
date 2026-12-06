# Hacker News

![Hacker News artwork with an orange paper airplane on ivory newsprint](docs/readme-header.jpg)

<img src="HackerNews/HackerNews/Assets.xcassets/AppIcon.appiconset/HackerNewsIcon.png" width="96" height="96" alt="Hacker News app icon, an orange folded page on a charcoal background">

A SwiftUI reader for the public Hacker News front page. Scroll to load more stories or pull down to refresh. Tap a headline to read the article or its comment count to open the discussion.

## Revisiting the app

I built this project in 2022 to practice SwiftUI lists, networking, and animation. The original app used a demo login and a list of titles and scores. When I came back to it, I wanted to get from launch to a story faster. The app now opens the public front page after a brief splash.

| Before the redesign | After the redesign |
| :---: | :---: |
| <img src="docs/screenshots/feed-before.png" width="280" alt="Original Hacker News feed with scores beside the headlines"> | <img src="docs/screenshots/feed-after.png" width="280" alt="Redesigned Hacker News front page with a larger lead story and source, points, and comment counts"> |

I gave the lead story its own panel and put the source above each headline so I can see where a link goes before opening it. The folded-page app icon uses the same orange and charcoal as the masthead.

Articles and discussions open in the app with loading and retry states. When a post has no external article, its headline opens the discussion too. The reading screen can also open the page in a browser.

| Dark mode | In-app discussion |
| :---: | :---: |
| <img src="docs/screenshots/feed-dark.png" width="260" alt="Hacker News front page in dark mode"> | <img src="docs/screenshots/discussion.png" width="260" alt="Hacker News comments for a story, open inside the app"> |

## Run locally

Open `HackerNews/HackerNews.xcodeproj` in Xcode and run the `HackerNews` scheme on an iPhone or iPad simulator running iOS 16.1 or later. You need an internet connection to load the front page, articles, and discussions. The public feed uses the [Hacker News Search API](https://hn.algolia.com/api) without an API key or login.

## Architecture

`NewsFeed` is the main-actor observable model for the front page. It loads and deduplicates API results, tracks refresh and pagination errors separately, and ignores page results from an earlier refresh. SwiftUI views render those states, and `WebView` loads articles and discussions with WebKit.

## Original demos

- [Demo 1](https://user-images.githubusercontent.com/105057858/202319987-008da3e4-a6a3-4aaa-9def-4623b5344dfb.mov)
- [Demo 2](https://user-images.githubusercontent.com/105057858/202320182-8816924b-e883-4b19-8d7c-3001c4d77de3.mov)
