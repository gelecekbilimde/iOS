//
//  BookmarkView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI

final class BookmarkService: ObservableObject {
    
    @Published var items: [ArticleItem] = []
    @Published var error: Error? = nil
    
    @MainActor
    func fetchInitialData() async {
        do {
            let data = try await LocalStorageManager.shared.fetchAllBookmarks().map { ArticleItem($0) }
            self.items = data
        } catch {
            self.error = error
            return
        }
    }
}

struct BookmarkView: View {

    /// Makaleler: sitedeki yazılar. Akış: Bilim Akışı'ndan "Sonra oku" ile kaydedilenler (Android 3.4.1 ile aynı).
    enum Part: String, CaseIterable, Identifiable {
        case articles = "Makaleler"
        case feed = "Akış"
        var id: String { rawValue }
    }

    @StateObject var service = BookmarkService()
    @State private var section: Part = .articles
    @State private var feedItems: [FeedItem] = []

    var items: [Binding<ArticleItem>] {
        $service.items.filter { $0.wrappedValue.isBookmarked }
    }

    var body: some View {
        Group {
            StyledList {
                Picker("Kaydedilenler", selection: $section) {
                    ForEach(Part.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .accessibilityIdentifier("bookmarks_section")

                switch section {
                case .articles: articles
                case .feed: feed
                }
            }
            .animation(.easeInOut, value: service.items)
            .task {
                await service.fetchInitialData()
            }
            .onAppear { feedItems = ReadingList.all() }
            .onReceive(NotificationCenter.default.publisher(for: ReadingList.changedNotification)) { _ in
                feedItems = ReadingList.all()
            }
            .navigationTitle("Kaydedilenler")
        }
    }

    @ViewBuilder private var articles: some View {
        if items.isEmpty {
            EmptyMessage(text: "Herhangi bir sonuc bulunamadi")
        } else {
            ForEach(items, id: \.id) { item in
                ArticleCardView(article: item)
                    .background(
                        NavigationLink(destination: ArticleDetailView(id: item.id), label: {
                            EmptyView()
                                .frame(width: 0)
                        })
                    )
            }
        }
    }

    @ViewBuilder private var feed: some View {
        if feedItems.isEmpty {
            EmptyMessage(text: "Akışta bir içeriği açıp \"Sonra oku\"ya dokunduğunda burada görünür.")
                .accessibilityIdentifier("saved_feed_empty")
        } else {
            ForEach(feedItems) { item in
                NavigationLink {
                    FeedDetailView(item: item)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text([item.categoryLabel, item.type.label].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text(item.title)
                            .font(.system(.headline, design: .serif))
                            .foregroundStyle(.primary)
                            .accessibilityIdentifier("saved_feed_title")
                        if let source = item.sourceName {
                            Text(source).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .accessibilityIdentifier("saved_feed_item")
                .swipeActions {
                    Button("Kaldır", role: .destructive) { ReadingList.toggle(item) }
                }
            }
        }
    }
}

private struct EmptyMessage: View {
    let text: String

    var body: some View {
        if #available(iOS 17.0, *) {
            ContentUnavailableView(text, systemImage: "magnifyingglass")
        } else {
            VStack {
                Image(systemName: "magnifyingglass")
                    .resizable()
                    .frame(width: 56, height: 56)
                Text(text)
                    .font(.title)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

#Preview {
    BookmarkView()
}
