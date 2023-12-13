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
    
    @Published var selectedCategory: Category? = nil
    @Published var articles: [Article] = []
    @Published var isLoading: Bool = false
    @Published var error: Error? = nil
    
    @Published var cursor: Int? = nil
    @Published var isFetchedFirstPage: Bool = false
    @Published var fetchingNextPage: Bool = false
    private(set) var page: Int = 1
    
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
        
        // TODO: Category Selection
    }
    
    @MainActor
    func fetchFirstPage() async {
        guard !isFetchedFirstPage else { return }
        defer { isFetchedFirstPage = true }

        await retrieveData()
    }
    
    @MainActor
    func retrieveData() async {
        isLoading = true
        defer { isLoading = false }
        let request = ArticleListRequest(page: self.page, category: nil)
        
        do {
            print("requesting page: \(page)")
            let data: [Article] = try await BaseAPI.shared.execute(request: request.urlRequest())
            self.articles.append(contentsOf: data)
            self.page += 1
            print("next page value is \(page)")
        } catch {
            self.error = error
        }
    }
    
    @MainActor
    func fetchNextPageIfNeeded(_ cursor: Int) async {
        guard !fetchingNextPage,
            shouldFetchNextPage(cursor) else { return }
        defer { fetchingNextPage = false }
        await retrieveData()
    }
    
    func shouldFetchNextPage(_ cursor: Int) -> Bool {
        guard let itemIndex = articles.firstIndex(where: { $0.id == cursor }) else { return false }
        
        // threshold = 3 check
        let threshold: Int = 3
        let count = self.articles.count
        let distance = self.articles.distance(from: itemIndex, to: articles.endIndex)
        
        let offset = threshold < count ? threshold : count - 1
        return offset == (distance - 1)
    }
}
