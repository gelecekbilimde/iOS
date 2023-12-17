//
//  CategoryFilter.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 13/12/2023.
//

import SwiftUI


struct CategoryFilter: View {
    
    @Binding var selectedCategory: Category?
    
    var categoryOrder: [Category] {
        let categories = Category.allCases.map { ($0, selectedCategory == $0 )}
          
        return [
            categories.filter { $1 },
            categories.filter { !$1 }
        ].flatMap { $0.map { $0.0}}
    }
    
    var body: some View {
        ScrollViewReader { scroll in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    Color.clear
                        .id("scroll")
                    ForEach(categoryOrder, id: \.self) { category in
                        Button {
                            if category == selectedCategory {
                                selectedCategory = nil
                            } else {
                                selectedCategory = category
                            }
                        } label: {
                            Text(category.description)
                                .chip(bgColor: selectedCategory == category ? .green: .blue)
                        }
                    }
                }
                .padding(.trailing, 16)
            }
            .onChange(of: selectedCategory, perform: { _ in
                if let selectedCategory {
                    scroll.scrollTo("scroll", anchor: .leading)
                }
            })
            .padding(.vertical, 8)
            .foregroundStyle(.white)
        }
        .listRowInsets(.init(top: 0, leading: 0, bottom: 0, trailing: 0))
    }
}

#Preview {
   
    
    CategoryFilter(selectedCategory: .constant(.astronomy))
}
