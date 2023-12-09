//
//  Home.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI

struct HomeView: View {
    var body: some View {
        NavigationView {
            StyledList {
                Section {
                    Color.red
                        .frame(height: 500)
                    Color.red
                        .frame(height: 500)
                } header: {
                    ScrollView(.horizontal) {
                        HStack(spacing: 4) {
                            Text("Tip")
                                .chip()
                            Text("Fizik")
                                .chip()

                            Text("Astronomi")
                                .chip()

                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.vertical, 8)
                    .padding(.top, 12)
                    .foregroundStyle(.white)
                    .listRowInsets(.init(top: 0, leading: 0, bottom: 0, trailing: 0))
                }
            }
            .navigationTitle("Ana sayfa")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

#Preview {
    HomeView()
}
