//
//  HomeService.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import Combine
import SwiftUI

final class HomeService: ObservableObject {
    
    @Published var selectedCategory: Category? = nil
    @Published var articles: [Article] = []
    
    @Published var cursor: Int? = nil
    var page: Int = 1
    
    private(set) var cancellables: Set<AnyCancellable> = .init()
    
    init() {
        $cursor
            .compactMap { $0 }
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { nextCursor in
                // fetch nextPage
            }
            .store(in: &cancellables)
    }
    
    @MainActor
    func retrieveData(page: Int) async {
        let request = ArticleListRequest(page: page, category: nil)
        
        do {
            let data: [Article] = try await BaseAPI.shared.execute(request: request.urlRequest())
            self.articles.append(contentsOf: data)
            self.page += 1
        } catch {
            print(error)
        }
    }
    
    @MainActor
    func fetchNextPageIfNeeded(_ cursor: Int) {
        guard let index = articles.firstIndex(where: { $0.id == cursor }) else { return }
        
        // threshold = 3 check
        
    }
}
