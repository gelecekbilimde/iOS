//
//  WebView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 11/12/2023.
//

import SwiftUI
import WebKit

struct HTMLView: UIViewRepresentable {
    // 1
    let htmlString: String
    @Binding var size: CGSize
    let webView: WKWebView = WKWebView()
    
    var sizeObserver: NSKeyValueObservation?
    
    // 2
    func makeUIView(context: Context) -> WKWebView {
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.isScrollEnabled = false //<-- Here
        webView.navigationDelegate = context.coordinator
        return webView
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }
    
    // 3
    func updateUIView(_ webView: WKWebView, context: Context) {
        webView.loadHTMLString(htmlString, baseURL: nil)
    }
    
    class Coordinator: NSObject, WKNavigationDelegate {
        let parent: HTMLView
        var sizeObserver: NSKeyValueObservation?
        
        init(parent: HTMLView) {
            self.parent = parent
            sizeObserver = parent.webView.scrollView.observe(\.contentSize, options: [.new], changeHandler: { (object, change) in
                parent.size = change.newValue ?? .zero
            })
        }
        
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if navigationAction.navigationType == .linkActivated,
                let url = navigationAction.request.url {
                decisionHandler(.cancel)
                UIApplication.shared.open(url)
            } else {
                decisionHandler(.allow)
            }
        }
    }
}
