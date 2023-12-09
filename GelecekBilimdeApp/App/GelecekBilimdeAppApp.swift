//
//  GelecekBilimdeAppApp.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI

@main
struct GelecekBilimdeAppApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView()
                    .tabItem { Image(systemName: "house") }
                
                BookmarkView()
                    .tabItem { Image(systemName: "bookmark") }
                
                ProfileView()
                    .tabItem { Image(systemName: "person") }
            }
        }
    }
}
