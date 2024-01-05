//
//  HomeService.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import Combine
import SwiftUI
import Collections

final class HomeService: ObservableObject {
    
    @Published var selectedDate: Date? = nil
    @Published var selectedCategory: Category? = nil
    @Published var articles: OrderedSet<ArticleItem> = []
    @Published var isLoading: Bool = false
    @Published var error: Error? = nil
    
    @Published var cursor: Int? = nil
    @Published var isFetchedFirstPage: Bool = false
    @Published var fetchingNextPage: Bool = false
    @Published private(set) var page: Int = 1
    @Published var shouldScrollUp: Bool = false
    
    private(set) var cancellables: Set<AnyCancellable> = .init()
    
    init() {
        $cursor
            .compactMap { $0 }
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { nextCursor in
                // fetch nextPage
                Task { @MainActor in
                    await self.fetchNextPageIfNeeded(nextCursor)
                }
            }
            .store(in: &cancellables)
        
        $selectedCategory
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { newCategory in
                Task { @MainActor in
                    await self.fetchAfterFilterChange(newCategory: newCategory, newDate: self.selectedDate)
                }
            }
            .store(in: &cancellables)
        
        $selectedDate
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { newDate in
                Task { @MainActor in
                    await self.fetchAfterFilterChange(newCategory: self.selectedCategory, newDate: newDate)
                }
            }
            .store(in: &cancellables)
    }
    
    @MainActor
    func updateBookmarks() async {
        do {
            let bookmarks = try await LocalStorageManager.shared.fetchAllBookmarks()
            
            for i in 0..<articles.count {
                if bookmarks.contains(where: { $0._id == articles[i].id }) {
                    var newItem = articles[i]
                    newItem.isBookmarked = true
                    articles.update(newItem, at: i)
                } else {
                    var newItem = articles[i]
                    newItem.isBookmarked = false
                    articles.update(newItem, at: i)
                }
            }
            
        } catch {
            return
        }
    }
    
    @MainActor
    func fetchInitialData() async {
        await updateBookmarks()
        guard !isFetchedFirstPage else { return }
        defer { isFetchedFirstPage = true }
        
        isLoading = true
        defer { isLoading = false }

        await retrieveData()
    }
    
    @MainActor
    func fetchAfterFilterChange(newCategory: Category?, newDate: Date?) async {
        isLoading = true
        defer { isLoading = false }
        self.page = 1
        do {
            let data: [ArticleItem] = try await fetchData(for: self.page, for: newCategory, date: newDate)
            self.articles = .init(data)
            shouldScrollUp = true
        } catch {
            self.error = error
        }
    }
    
    @MainActor
    func retrieveData() async {
        do {
            print("requesting page: \(page)")
            let data = try await fetchData(for: self.page, for: self.selectedCategory, date: selectedDate)
            self.articles.append(contentsOf: data)
            self.page += 1
            print("next page value is \(page)")
        } catch {
            self.error = error
        }
    }
    
    func fetchData(for page: Int, for category: Category?, date: Date?) async throws -> [ArticleItem] {
        let request = ArticleListRequest(
            page: page,
            categories: category?.rawValue,
            selectedDay: date
        )
        
        let data: [ArticleResult] = try await BaseAPI.shared.execute(request: request.urlRequest())
        
        let articleItems = data.map { ArticleItem($0) }
        let updatedData = await BookmarkManager.shared.addBookmarkState(to: articleItems)
        return updatedData
    }
    
    @MainActor
    func fetchNextPageIfNeeded(_ cursor: Int) async {
        guard !fetchingNextPage,
            shouldFetchNextPage(cursor) else { return }
        defer { fetchingNextPage = false }
        await retrieveData()
    }
    
    func shouldFetchNextPage(_ cursor: Int) -> Bool {
        guard articles.count > 5,
            let itemIndex = articles.firstIndex(where: { $0.id == cursor }) else { return false }
        
        // threshold = 3 check
        let threshold: Int = 3
        let count = self.articles.count
        let distance = self.articles.distance(from: itemIndex, to: articles.endIndex)
        
        let offset = threshold < count ? threshold : count - 1
        return offset == (distance - 1)
    }
}
