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
        case loading, loaded, failed
    }

    let url: URL
    @Binding var loadState: LoadState

    func makeCoordinator() -> Coordinator {
        Coordinator(loadState: $loadState)
    }

    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView()
        view.navigationDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = true
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        guard context.coordinator.requestedURL != url else { return }
        context.coordinator.requestedURL = url
        view.load(URLRequest(url: url))
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var requestedURL: URL?
        private var loadState: Binding<LoadState>

        init(loadState: Binding<LoadState>) {
            self.loadState = loadState
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            loadState.wrappedValue = .loaded
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            showFailure(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            showFailure(error)
        }

        private func showFailure(_ error: Error) {
            guard (error as? URLError)?.code != .cancelled else { return }
            loadState.wrappedValue = .failed
        }
    }
}
