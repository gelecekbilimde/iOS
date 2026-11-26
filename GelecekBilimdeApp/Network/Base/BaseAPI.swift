//
//  BaseAPI.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import Foundation
import OSLog

public enum NetworkError: String, LocalizedError {
    case decodingFailed = "Problem occured during decoding."
    case encodingFailed = "Parameter encoding failed."
    case missingURL = "URL is nil."
    case tokenExpired = "Your session is expired. Please sign in again."

    public var errorDescription: String? {
        self.rawValue
    }
}

enum Secrets {
    static var youtubeApi: String {
        Bundle.main.object(forInfoDictionaryKey: "YOUTUBE_API_KEY") as? String ?? ""
    }
    static var channelID: String {
        (Bundle.main.object(forInfoDictionaryKey: "CHANNEL_ID") as? String)
            .flatMap { $0.isEmpty ? nil : $0 } ?? "UC03cpKIZShIWoSBhfVE5bog"
    }
    static var playlistId: String {
        (Bundle.main.object(forInfoDictionaryKey: "PLAYLIST_ID") as? String)
            .flatMap { $0.isEmpty ? nil : $0 } ?? "UU03cpKIZShIWoSBhfVE5bog"
    }
}

protocol BaseNetwork {
    func execute<T: Decodable>(request: URLRequest) async throws -> T
}

final class BaseAPI: BaseNetwork {
    
    typealias NetworkResponse = (data: Data, response: URLResponse)
    
    static let shared: BaseAPI = BaseAPI()
    
    func execute<T: Decodable>(request: URLRequest) async throws -> T {
        logger.debug("Execute Called for path: \(request.url?.absoluteString ?? "")")
        let response: NetworkResponse = try await session.data(for: request)
        do {
            let decodedData = try jsonDecoder.decode(T.self, from: response.data)
            logger.debug("Successful: \(request.url?.absoluteString ?? "")")
            return decodedData
        } catch {
            logger.error("Decoding error:  \(request.url?.absoluteString ?? "") \n \(error.localizedDescription)")
            throw error
        }
    }
        
    private let session: URLSession
    private let jsonDecoder = JSONDecoder()
    
    private init(session: URLSession = .shared) {
        self.session = session
    }

    private let logger = AppLogger(category: "BaseAPI")
}
