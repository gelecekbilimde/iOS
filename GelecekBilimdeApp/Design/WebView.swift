//
//  WebView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 11/12/2023.
//

import SwiftUI
import WebKit

struct WebView: UIViewRepresentable {
    // 1
    let htmlString: String
    
    // 2
    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.scrollView.showsVerticalScrollIndicator = false

        return webView
    }
    
    // 3
    func updateUIView(_ webView: WKWebView, context: Context) {
        webView.loadHTMLString(htmlString, baseURL: nil)
    }
}
