//
//  GelecekBilimdeAppApp.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI
import RealmSwift

@main
struct GelecekBilimdeAppApp: SwiftUI.App {
    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView()
                    .tabItem { Image(systemName: "house") }
                
                VideoListView()
                    .tabItem { Image(.icons8PlayButton).renderingMode(.template) }
                
                BookmarkView()
                    .tabItem { Image(systemName: "bookmark") }
                
                AboutTabView()
                    .tabItem { Image(systemName: "person") }
            }
        }
        .environment(\.realmConfiguration, .defaultConfiguration)
    }
}
