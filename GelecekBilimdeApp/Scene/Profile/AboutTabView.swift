//
//  ProfileView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI

enum AboutViewSection: Int, CaseIterable {
    var id: Int { rawValue }
    
    case supportUs = 0
    case socialMedia
    case developerInfo
    
    var title: String {
        switch self {
        case .supportUs: "Destekle"
        case .socialMedia: "Sosyal Medya"
        case .developerInfo: "Geliştirici Bilgileri"
        }
    }
    
    var rows: [AboutViewRow] {
        switch self {
        case .supportUs: [.supportUs]
        case .socialMedia: [.twitch, .youtube, .twitter, .instagram, .spotify]
        case .developerInfo: [.canyoldas]
        }
    }
}

enum AboutViewRow: Int, Identifiable {
    var id: Int { rawValue }
    
    case supportUs = 0
    case twitch
    case youtube
    case twitter
    case instagram
    case spotify
    case canyoldas
    
    var title: String {
        switch self {
        case .supportUs: "Bizi destekle"
        case .twitch: "Twitch"
        case .youtube: "Youtube"
        case .twitter: "Twitter"
        case .instagram: "Instagram"
        case .spotify: "Spotify"
        case .canyoldas: "Can Yoldaş"
        }
    }
    
    var icon: Image {
        switch self {
        case .supportUs: Image(.supportIcon)
        case .twitch: Image(.twitchIcon)
        case .youtube: Image(.youtubeWhiteIcon)
        case .twitter: Image(.twitterIcon)
        case .instagram: Image(.instagramIcon)
        case .spotify: Image(.spotifyIcon)
        case .canyoldas: Image(.developerIcon)
        }
    }
    
    var url: URL? {
        switch self {
        case .supportUs: URL(string: "https://www.gelecekbilimde.net/destek")
        case .twitch: URL(string: "https://www.twitch.tv/gelecekbilimde")
        case .youtube: URL(string: "https://www.youtube.com/channel/UC03cpKIZShIWoSBhfVE5bog")
        case .twitter: URL(string: "https://twitter.com/gelecekbilimde")
        case .instagram: URL(string: "https://www.instagram.com/gelecekbilimde")
        case .spotify: URL(string: "https://open.spotify.com/show/7sOZipKq6PbX2REe9zqLml?nd=1")
        case .canyoldas: URL(string: "https://www.github.com/canyoldas0")
        }
    }
}


struct AboutTabView: View {
    enum AboutPath: Hashable {
        case url(URL?)
    }
    
    @State var path: [AboutPath] = []
    @Environment(\.openURL) var openURL
    
    var sections: [AboutViewSection] = AboutViewSection.allCases
    
    var body: some View {
        NavigationStack(path: $path) {
            List {
                ForEach(sections, id: \.id) { section in
                    Section {
                        ForEach(section.rows, id: \.id) { row in
                            NavigationLink(destination: WebView(url: row.url)) {
                                Label {
                                    Text(row.title)
                                        .foregroundStyle(.foreground)
                                } icon: {
                                    row.icon
                                        .renderingMode(.template)
                                        .foregroundStyle(.foreground)
                                }
                            }
                             
                        }
                    } header: {
                        Text(section.title)
                    }
                    .textCase(.none)
                }
            }
            .navigationTitle("Hakkımızda")
//            .navigationDestination(item: $path) { path in
//                switch path {
//                case .url(let url): WebView(url: url)
//                }
//            }
        }
    }
}

#Preview {
    AboutTabView()
}
