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
                        VStack(alignment: .leading, spacing: 12) {
                            RemoteImage(url: article.coverUrl) {
                                $0.scaledToFill()
                            } placeholder: {
                                ZStack {
                                    Color.gray
                                    Image(systemName: "bookmark")
                                }
                            }
                            .aspectRatio(CGSize(width: 16, height: 9), contentMode: .fill)
                            .frame(maxWidth: .infinity, maxHeight: 210)
                            .clipShape(RoundedRectangle(cornerRadius: 12))

                            VStack(alignment: .leading) {
                                Text( "\(article.title ?? "")")
                                    .font(.headline)
                                Text( "\(article.description ?? "")")
                                    .font(.caption)
                            }
                        }
                        .padding(.vertical, 8)
                        .frame(alignment: .center)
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
//            .navigationBarTitleDisplayMode(.inline)
        }
        .task {
            await service.retrieveData()
        }
    }
}

#Preview {
    HomeView()
}
