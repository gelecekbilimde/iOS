//
//  ArticleCardView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 11/12/2023.
//

import SwiftUI

struct ArticleCardView: View {
    
    let article: Article
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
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
            .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading) {
                Text( "\(article.title ?? "")")
                    .font(.headline)
                Text( "\(article.description ?? "")")
                    .font(.caption)
            }
        }
        .padding(.vertical, 8)
        .frame(alignment: .center)
    }
}

//#Preview {
//    ArticleCardView()
//}
