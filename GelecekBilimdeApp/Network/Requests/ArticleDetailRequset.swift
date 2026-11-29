//
//  ArticleDetailRequest.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 11/12/2023.
//

import Foundation

struct ArticleDetailRequest: Requestable {
    let id: Int
    
    func urlRequest() throws -> URLRequest {
        try ApiServiceProvider.returnUrlRequest(
            
            path: Endpoints.GelecekBilimde.postDetail(id).endpoint,
            data: self)
    }
}
