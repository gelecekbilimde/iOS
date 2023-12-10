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
    
    
    @MainActor
    func retrieveData() async {
        let request = ArticleListRequest(page: nil, category: nil)
        
        do {
            let data: [ArticleListResponse] = try await BaseAPI.shared.execute(request: request.urlRequest())
            print(data)
            print("DATA COUNT: \(data.count)")
        } catch {
            print(error)
        }
    }
}
