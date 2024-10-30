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
extension Date {
    func monthYearString() -> (before: String, after: String) {
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month], from: self)
        
        guard let year = components.year, let month = components.month else {
            return ("", "")
        }
        
      
        if month == 12 {
            components.year = year + 1
            components.month = 1
        } else {
            components.month = month + 1
        }
        let nextMonth = calendar.date(from: components)
        let before = nextMonth?.iso8601String ?? ""
        
        
        components.year = year
        components.month = month
        let currentMonth = calendar.date(from: components)
        let after = currentMonth?.iso8601String ?? ""
        
        return (before, after)
    }
}

extension Date {
    var iso8601String: String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withDashSeparatorInDate, .withColonSeparatorInTime, .withTimeZone]
        return formatter.string(from: self)
    }
}


extension Optional where Wrapped == Date {
    
    func gbAPIComponent() -> (before: String?,after: String?) {
        guard let self else { return (nil, nil) }
        return gbAPIComponent()
    }
}

