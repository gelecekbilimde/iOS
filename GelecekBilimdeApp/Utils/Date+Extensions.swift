//
//  Date+Extensions.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 17/12/2023.
//

import Foundation

extension Date {
    
    /// Function that returns date in api format
    /// - Returns: (before,after) date strings.
    /// - `before` : the next day after the selected date
    /// - `after` : selected date.
    func gbAPIComponent() -> (before: String?,after: String?) {
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: self) else { return (nil,nil) }
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        
        let after = dateFormatter.string(from: self) + "T00:00:00"
        let before = dateFormatter.string(from: tomorrow) + "T00:00:00"
        
        return (before,after)
    }
}

extension Optional where Wrapped == Date {
    
    func gbAPIComponent() -> (before: String?,after: String?) {
        guard let self else { return (nil, nil) }
        return gbAPIComponent()
    }
}
