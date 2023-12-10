//
//  ArticleDetailView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 10/12/2023.
//

import SwiftUI

final class ArticleDetailService: ObservableObject {
   
    let id: Int
    
    init(id: Int) {
        self.id = id
    }
    
    @Published var article: Article? = nil
    @Published var error: Error? = nil
    
    @MainActor
    func retrieveContent() async {
        let request = ArticleDetailRequest(id: id)
        
        do {
            let data: Article? = try await BaseAPI.shared.execute(request: request.urlRequest())
            self.article = data
        } catch {
            self.error = error
        }
    }
    
    func htmlContent(content: String, imageUrl: String) -> String {
            """
            <html>
            <head>
            <meta name="viewport" content="width=device-width, initial scale=1">
            <style> p { color: black; } figcaption { color: black; } img { height: 200; width: 300; } a { color: black; }
            li { color: black; } h1 { color: black; } h2 { color: black; } h3 { color: black; } h4 { color: black; }
            </style>
            </head>
            <body style="background-color: white;font-family:Arial">
            <img src="\(imageUrl)"/>
            \(content)
            </body>
            </html>
            """
    }
}

struct ArticleDetailView: View {
    
    @StateObject var service: ArticleDetailService
    
    init(id: Int) {
        self._service = .init(wrappedValue: .init(id: id))
    }
    
    var body: some View {
        VStack {
            if let article = service.article,
               let content = article.content?.rendered {
                WebView(htmlString: service.htmlContent(content: content, imageUrl: article.coverUrl?.absoluteString ?? ""))
            } else {
                ProgressView()
                    
            }
        }
        .task {
            await service.retrieveContent()
        }
    }
}

//#Preview {
//    ArticleDetailView()
//}
