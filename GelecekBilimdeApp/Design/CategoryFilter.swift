//
//  CategoryFilter.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 13/12/2023.
//

import SwiftUI

struct CategoryFilter: View {
    
    @Binding var selectedCategory: Category?
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(Category.allCases, id: \.self) { category in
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
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 8)
        .foregroundStyle(.white)
        .listRowInsets(.init(top: 0, leading: 0, bottom: 0, trailing: 0))
    }
}

#Preview {
    CategoryFilter(selectedCategory: .constant(.anthropology))
}
