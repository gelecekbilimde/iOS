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
    
    @MainActor
    func retrieveData() async {
        let request = ArticleListRequest(page: nil, category: nil)
        
        do {
            let data: [Article] = try await BaseAPI.shared.execute(request: request.urlRequest())
            self.articles = data
        } catch {
            print(error)
        }
    }
}
