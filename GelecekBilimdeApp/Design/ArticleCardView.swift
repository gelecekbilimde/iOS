//
//  ArticleCardView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 11/12/2023.
//

import SwiftUI

struct ArticleCardView: View {
    
    @Binding var article: ArticleItem
    
    init(article: Binding<ArticleItem>) {
        self._article = article
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            RemoteImage(url: article.coverUrl) {
                $0.scaledToFill()
            } placeholder: {
                ZStack {
                    Color.secondary.opacity(0.15)
                    Image(systemName: "photo").foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(16 / 9, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityHidden(true)

            Text(article.title ?? "")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(3)

            HStack(alignment: .center, spacing: 8) {
                let meta = [article.authorName, article.date.map { PodcastFormat.date.string(from: $0) }]
                    .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
                Text(meta)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Button {
                    Task { @MainActor in
                        let isBookmarked = await BookmarkManager.shared.toggleBookmark(for: article)
                        self.article.isBookmarked = isBookmarked
                    }
                } label: {
                    Image(systemName: article.isBookmarked ? "bookmark.fill" : "bookmark")
                        .font(.title3)
                        .foregroundStyle(.tint)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(article.isBookmarked ? "Kaydedilenlerden çıkar" : "Kaydet")
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, 10)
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

