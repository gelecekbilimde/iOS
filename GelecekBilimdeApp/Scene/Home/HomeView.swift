//
//  Home.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI

struct HomeView: View {
    
    @StateObject var service: HomeService = HomeService()
    @State private var showDatePicker: Bool = false
    
    var body: some View {
        NavigationView {
            ScrollViewReader { scroll in
                StyledList {
                    Section {
                        EmptyView()
                            .id("top")
                        if !service.articles.isEmpty {
                            ForEach(service.articles, id: \.id) { article in
                                ArticleCardView(article: article)
                                    .background(
                                        NavigationLink(destination: ArticleDetailView(id: article.id), label: {
                                            EmptyView()
                                                .frame(width: 0)
                                        })
                                    )
                                    .onAppear { service.cursor = article.id }
                                    .if(service.isLoading) { $0.redacted(reason: .placeholder)}
                            }
                        } else if !service.isLoading {
                            // TODO:  Maybe a better icon?
                            ContentUnavailableView("Herhangi bir sonuc bulunamadi", systemImage: "magnifyingglass")
                        }
                    } header: {
                        CategoryFilter(selectedCategory: $service.selectedCategory)
                            .animation(.easeInOut, value: service.selectedCategory)
                            .id("filter")
                    }
                    
                }
                .onChange(of: service.shouldScrollUp) { _, newValue in
                    if newValue {
                        withAnimation {
                            // TODO: It breaks the app? investigate
//                            scroll.scrollTo("top")
                            service.shouldScrollUp = false
                        }
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Image(.gelecekBilimdeLogo)
                        .resizable()
                        .frame(width: 48, height: 48)
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showDatePicker = true
                    } label: {
                        Image(systemName: "calendar")
                    }
                }
            }
            .sheet(isPresented: $showDatePicker, content: {
                DatePickerSheet(date: $service.selectedDate, title: "Tarih secin")
            })
            .animation(.easeInOut, value: service.articles)
            .navigationTitle("Ana sayfa")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                await service.fetchInitialData()
            }
        }
    }
}

#Preview {
    HomeView()
}


