//
//  Home.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI
import Collections

struct HomeView: View {
    
    @StateObject var service: HomeService = HomeService()
    @State private var showDatePicker: Bool = false
    @StateObject private var networkManager = NetworkManager()
  
    var body: some View {
       
        NavigationStack {
            ScrollViewReader { scroll in
                StyledList {
                    Section {
                        EmptyView()
                            .id("top")
                        if !service.articles.isEmpty {
                            ForEach(service.articles.indices, id: \.self) { index in
                                ArticleCardView(article: .init(get: { service.articles[index] }, set: { service.articles.update($0, at: index)}))
                                    .background(
                                        NavigationLink(destination: ArticleDetailView(id:  service.articles[index].id), label: {
                                            EmptyView()
                                                .frame(width: 0)
                                        })
                                    )
                                    .onAppear { service.cursor = service.articles[index].id }
                                    .if(service.isLoading) { $0.redacted(reason: .placeholder)}
                            }
                        } else if !service.isLoading {
                            // TODO:  Maybe a better icon?
//                            if #available(iOS 17.0, *) {
//                                ContentUnavailableView("Herhangi bir sonuc bulunamadi", systemImage: "magnifyingglass")
//                            }
                            
                            if (NetworkManager().isConnected == false) {
                                
                                VStack {
                                    Image(systemName: "network.slash")
                                        .resizable()
                                        .frame(width: 56, height: 56)
                                    Text("İnternet Bağlantısı Yok")
                                        .font(.title)
                                        
                                }
                                .frame(maxWidth: .infinity)
                                
                            }
                            
                            
                            else {
                                VStack {
                                    Image(systemName: "magnifyingglass")
                                        .resizable()
                                        .frame(width: 56, height: 56)
                                    Text("Herhangi bir sonuc bulunamadi")
                                        .font(.title)
                                }
                               
                            }
                        }
                    } header: {
                        CategoryFilter(selectedCategory: $service.selectedCategory)
                            .animation(.easeInOut, value: service.selectedCategory)
                            .id("filter")
                    }
                    
                }
                .onChange(of: service.shouldScrollUp, perform: { newValue in
                    if newValue {
                        withAnimation {
                            // TODO: It breaks the app? investigate
//                            scroll.scrollTo("top")
                            service.shouldScrollUp = false
                        }
                    }
                })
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
                //DatePickerSheet(date: $service.selectedDate, title: "Tarih secin")
                MonthYearPickerSheet(date: $service.selectedDate, title: "Tarih secin")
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

