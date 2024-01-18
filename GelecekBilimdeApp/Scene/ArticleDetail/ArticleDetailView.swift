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
    
    @Published var article: ArticleResult? = nil
    @Published var error: Error? = nil
    
    @MainActor
    func retrieveContent() async {
        let request = ArticleDetailRequest(id: id)
        
        do {
            let data: ArticleResult? = try await BaseAPI.shared.execute(request: request.urlRequest())
            self.article = data
        } catch {
            self.error = error
        }
    }
    
    func htmlContent(content: String) -> String {
            """
            <html>
            <head>
            <meta name="viewport" content="width=device-width, initial scale=1">
            <style> p { color: black; } figcaption { color: black; } img { height: 200; width: 300; } a { color: black; }
            li { color: black; } h1 { color: black; } h2 { color: black; } h3 { color: black; } h4 { color: black; }
            </style>
            </head>
            <body style="background-color: white;font-family:Arial">
            \(content)
            </body>
            </html>
            """
    }
}

struct ArticleDetailView: View {
    
    @StateObject var service: ArticleDetailService
    @State var size: CGSize = .zero
    
    init(id: Int) {
        self._service = .init(wrappedValue: .init(id: id))
    }
    
    var body: some View {
        ScrollView {
            if let article = service.article,
               let content = article.content?.rendered {
                RemoteImage(url: article.coverUrl) {
                    $0.scaledToFill()
                } placeholder: {
                    ZStack {
                        Color.gray
                        Image(systemName: "bookmark")
                    }
                }
                .aspectRatio(CGSize(width: 16, height: 9), contentMode: .fill)
                .frame(maxWidth: .infinity, maxHeight: 210)
                HTMLView(htmlString: service.htmlContent(content: content), size: $size)
                    .frame(
                        minWidth: 0,
                        maxWidth: .infinity,
                        minHeight: 0,
                        idealHeight: size.height,
                        maxHeight: .infinity
                    )
            } else {
                ProgressView()
                    
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await service.retrieveContent()
        }
    }
}

//#Preview {
//    ArticleDetailView()
//}
