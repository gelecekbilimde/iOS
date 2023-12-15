//
//  Home.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI

struct HomeView: View {
    
    @StateObject var service: HomeService = HomeService()
    
    var body: some View {
        NavigationView {
            StyledList {
                Section {
                    ForEach(service.articles, id: \.id) { article in
                        ArticleCardView(article: article)
                            .background(
                                NavigationLink(destination: ArticleDetailView(id: article.id), label: {
                                    EmptyView()
                                        .frame(width: 0)
                                })
                            )
                            .onAppear { service.cursor = article.id }
                    }
                } header: {
                    CategoryFilter(selectedCategory: $service.selectedCategory)
                        .animation(.easeInOut, value: service.selectedCategory)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Image(.gelecekBilimdeLogo)
                        .resizable()
                        .frame(width: 48, height: 48)
                }
            }
            .navigationTitle("Ana sayfa")
        }
        .task {
            await service.fetchFirstPage()
        }
    }
}

#Preview {
    HomeView()
}
