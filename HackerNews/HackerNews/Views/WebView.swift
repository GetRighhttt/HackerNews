//
//  WebView.swift
//  HackerNews
//
//  Created by Stefan Bayne on 11/16/22.
//

//
//  WebView.swift
//  HackerNews
//

import SwiftUI
import WebKit

/// Bridges WebKit navigation state to SwiftUI and skips duplicate loads during view updates.
///
/// - Author: Stefan Bayne
/// - Since: 2022-11-16
struct WebView: UIViewRepresentable {
    enum LoadState {
        case loading
        case loaded
        case failed(URL)
    }

    let url: URL
    let attempt: Int
    @Binding var loadState: LoadState
    @Binding var currentPageURL: URL?

    func makeCoordinator() -> Coordinator {
        Coordinator(loadState: $loadState, currentPageURL: $currentPageURL)
    }

    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView()
        context.coordinator.observeNavigation(in: view)
        view.allowsBackForwardNavigationGestures = true
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        context.coordinator.load(url, attempt: attempt, in: view)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        private let loadState: Binding<LoadState>
        private let currentPageURL: Binding<URL?>
        private var requestedLoad: (url: URL, attempt: Int)?
        private var navigationActionURL: URL?
        private var pendingURL: URL?
        private var activeNavigation: WKNavigation?
        private var urlObservation: NSKeyValueObservation?

        init(loadState: Binding<LoadState>, currentPageURL: Binding<URL?>) {
            self.loadState = loadState
            self.currentPageURL = currentPageURL
        }

        func observeNavigation(in webView: WKWebView) {
            webView.navigationDelegate = self
            // Fragment and history changes can update the URL without loading a document.
            urlObservation = webView.observe(\.url) { [weak self] webView, _ in
                Task { @MainActor [weak self, weak webView] in
                    guard let self, let webView, !webView.isLoading,
                          case .loaded = self.loadState.wrappedValue else { return }
                    self.currentPageURL.wrappedValue = webView.url
                }
            }
        }

        func load(_ url: URL, attempt: Int, in webView: WKWebView) {
            guard requestedLoad?.url != url || requestedLoad?.attempt != attempt else { return }
            requestedLoad = (url, attempt)
            pendingURL = url
            navigationActionURL = nil
            activeNavigation = webView.load(URLRequest(url: url))
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if navigationAction.targetFrame?.isMainFrame == true {
                navigationActionURL = navigationAction.request.url
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            activeNavigation = navigation
            pendingURL = navigationActionURL ?? pendingURL
            navigationActionURL = nil
            loadState.wrappedValue = .loading
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            guard navigation === activeNavigation else { return }
            currentPageURL.wrappedValue = webView.url
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard navigation === activeNavigation else { return }
            currentPageURL.wrappedValue = webView.url
            loadState.wrappedValue = .loaded
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            showFailure(error, for: navigation)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            showFailure(error, for: navigation)
        }

        private func showFailure(_ error: Error, for navigation: WKNavigation?) {
            guard navigation === activeNavigation else { return }
            if (error as? URLError)?.code == .cancelled, currentPageURL.wrappedValue != nil {
                loadState.wrappedValue = .loaded
                return
            }
            let info = (error as NSError).userInfo
            let failingURL = (info[NSURLErrorFailingURLErrorKey] as? URL)
                ?? (info[NSURLErrorFailingURLStringErrorKey] as? String).flatMap { URL(string: $0) }
                ?? pendingURL
            if let failingURL {
                loadState.wrappedValue = .failed(failingURL)
            }
        }
    }
}
