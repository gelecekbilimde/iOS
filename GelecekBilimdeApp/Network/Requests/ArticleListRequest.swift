//
//  ArticleListRequest.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 10/12/2023.
//

import Foundation

struct ArticleListRequest: Requestable {
    let page: Int? 
    let category: String?

    func urlRequest() throws -> URLRequest {
        try ApiServiceProvider.returnUrlRequest(
            method: .get,
            path: Endpoints.GelecekBilimde.posts.endpoint,
            data: self
        )
    }
}

struct ArticleListResponse: Decodable {
    let id: Int
//    let date: Date
//    let title: Rendered
}

struct Rendered: Decodable {
    let rendered: String?
}

