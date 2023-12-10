//
//  URLProvider.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 10/12/2023.
//

import Foundation

public protocol Requestable: Encodable {
    func urlRequest() throws -> URLRequest
}

enum HTTPMethod: String {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case delete = "DELETE"
}

class ApiServiceProvider {
    
    static func returnUrlRequest<T: Encodable>(
        method: HTTPMethod = .get,
        baseUrl: String = Endpoints.GelecekBilimde.base,
        path: String? = nil,
        data: T
    ) throws -> URLRequest {
        
        guard var url = URL(string: baseUrl) else { throw NetworkError.missingURL }
        
        if let path = path {
            url = url.appendingPathComponent(path)
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
//        request.headers = headers()
        
        try configureEncoding(
            params: data.asDictionary(),
            method: method,
            request: &request
        )
        
        return request
    }
    
    private static func configureEncoding(
        params: Parameters?,
        method: HTTPMethod,
        request: inout URLRequest
    ) throws {
        switch method {
        case .post, .put:
            try ParameterEncoding.jsonEncoding.encode(urlRequest: &request, parameters: params)
        case .get:
            try ParameterEncoding.urlEncoding.encode(urlRequest: &request, parameters: params)
        default:
            try ParameterEncoding.urlEncoding.encode(urlRequest: &request, parameters: params)
        }
    }
    
    private static func headers() -> HTTPHeaders {
        var httpHeaders = HTTPHeaders()
        httpHeaders.add(HTTPHeader(name: HTTPHeaderFields.contentType.value.0, value: HTTPHeaderFields.contentType.value.1))
        return httpHeaders
    }
}
