import Foundation
struct ArticleListRequest: Requestable {
    let page: Int?
    let categories: Int?
    let before: String?
    let after: String?
    
    init(page: Int?, categories: Int?, selectedDay: Date?) {
        self.page = page
        self.categories = categories
        
        if let selectedDay = selectedDay {
            let selectedDayComponents = selectedDay.monthYearString()
            self.before = selectedDayComponents.before
            self.after = selectedDayComponents.after
        } else {
            self.before = nil
            self.after = nil
        }
    }

    func urlRequest() throws -> URLRequest {
        try ApiServiceProvider.returnUrlRequest(
            method: .get,
            path: Endpoints.GelecekBilimde.posts.endpoint,
            data: self
        )
    }
    
    
}


