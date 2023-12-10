//
//  String+Extension.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 10/12/2023.
//

import Foundation

//extension String {
//    @MainActor
//   func convertHTMLEntities() -> String {
//        guard let data = self.data(using: .utf8) else {
//            return ""
//        }
//
//        let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
//            .documentType: NSAttributedString.DocumentType.html,
//            .characterEncoding: String.Encoding.utf8.rawValue
//        ]
//
//        guard let attributedString = try? NSAttributedString(data: data, options: options, documentAttributes: nil) else {
//            return ""
//        }
//        return attributedString.string
//    }
//    
//    func cleanString() -> String { replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression, range: nil) }
//}
