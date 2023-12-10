//
//  URLRequest+Extension.swift
//  PlaylistMaker
//
//  Created by Can Yoldas on 28/07/2023.
//

import Foundation

extension URLRequest {
    
     var headers: HTTPHeaders {
        get { allHTTPHeaderFields.map(HTTPHeaders.init) ?? HTTPHeaders() }
        set { allHTTPHeaderFields = newValue.dictionary }
     }
}
