//
//  ArticleCardView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 11/12/2023.
//

import SwiftUI

struct ArticleCardView: View {
    
    @Binding var article: Article
    
    init(article: Binding<Article>) {
        self._article = article
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            RemoteImage(url: article.coverUrl) {
                $0.scaledToFill()
            } placeholder: {
                ZStack {
                    Color.gray
                    Image(systemName: "placeholdertext.fill")
                }
            }
            .aspectRatio(CGSize(width: 16, height: 9), contentMode: .fill)
            .frame(maxWidth: UIScreen.main.bounds.width - 32, maxHeight: 210)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading) {
                HStack {
                    VStack(alignment: .leading) {
                        if let authorInfo = article.authorInfo,
                           let name = authorInfo.name {
                            HStack(spacing: 2) {
                                Image(systemName: "person")
                                Text(name)
                                    .font(.caption2)
                            }
                        }
                        if let date = article.date {
                            Text("\(date.formatted())")
                                .font(.caption)
                        }
                    }
                    
                Spacer()
                    
                    Button {
                        Task { @MainActor in 
                            let new = await BookmarkManager.shared.toggleBookmark(for: article)
                            self.article = new
                        }
                    } label: {
                        Image(systemName: article.isBookmarked ? "bookmark.fill": "bookmark")
                    }
                }
                
                Text( "\(article.title ?? "")")
                    .font(.headline)
                Text( "\(article.description ?? "")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, 8)
        .frame(alignment: .center)
    }
}

extension DateFormatter {
    static let apiFormatter = getApiFormatter()
}

func getApiFormatter() -> DateFormatter {
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
    formatter.calendar = Calendar.current
    return formatter
}
