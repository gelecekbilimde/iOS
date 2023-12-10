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
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 4) {
                            ForEach(Category.allCases, id: \.self) { category in
                                Text(category.description)
                                    .chip()
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.vertical, 8)
                    .foregroundStyle(.white)
                    .listRowInsets(.init(top: 0, leading: 0, bottom: 0, trailing: 0))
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
