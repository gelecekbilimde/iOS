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
    case joinUs
    case socialMedia
    case developerInfo
 
    var title: String {
        switch self {
        case .supportUs: "Destekle"
        case.joinUs: "Aramıza Katıl"
            //Gönüllümüz ol tarzı bir şey
            //birlikte.gelecekbilimde.net
        case .socialMedia: "Sosyal Medya"
        case .developerInfo: "Geliştirici Bilgileri"
        }
    }
    
    var rows: [AboutViewRow] {
        switch self {
        case .supportUs: [.supportUs]
        case .joinUs:[.joinToUs]
        case .socialMedia: [.youtube, .x, .instagram, .spotify]
        case .developerInfo: [.canyoldas,.melihatalay]
        
       
            
        }
    }
}

enum AboutViewRow: Int, Identifiable {
    var id: Int { rawValue }
    
    case supportUs = 0
    case joinToUs

    case youtube
    case x
    case instagram
    case spotify
    case canyoldas
    case melihatalay
   
    
    var title: String {
        switch self {
        case .supportUs: "Bizi destekle"

        case.joinToUs :"Aramıza Katıl"
        case .youtube: "Youtube"
        case .x: "x"
        case .instagram: "Instagram"
        case .spotify: "Spotify"
        case .canyoldas: "Can Yoldaş"
        case .melihatalay:"Melih Atalay"
        }
    }
    
    var icon: Image {
        switch self {
            
        case .supportUs: Image(.supportIcon)
        case.joinToUs: Image(.communityIcon)

        case .youtube: Image(.youtubeWhiteIcon)
        case .x: Image(.xIcon)
        case .instagram: Image(.instagramIcon)
        case .spotify: Image(.spotifyIcon)
        case .canyoldas: Image(.developerIcon)
        case .melihatalay: Image(.developerIcon)
       
       
        }
    }
    
    var url: URL? {
        switch self {
        case .supportUs: URL(string: "https://www.gelecekbilimde.net/destek")
        case .joinToUs:URL(string:"https://docs.google.com/forms/d/e/1FAIpQLSdsFcsi7s_hl65jF2pAt2GPxsmdmFc6liSjTsgy1XKAJTSEzg/viewform")

        case .youtube: URL(string: "https://www.youtube.com/channel/UC03cpKIZShIWoSBhfVE5bog")
        case .x: URL(string: "https://twitter.com/gelecekbilimde")
        case .instagram: URL(string: "https://www.instagram.com/gelecekbilimde")
        case .spotify: URL(string: "https://open.spotify.com/show/7sOZipKq6PbX2REe9zqLml?nd=1")
        case .canyoldas: URL(string: "https://www.github.com/canyoldas0")
        case .melihatalay: URL(string: "https://www.github.com/MelihAtalay")
      
        }
    }
}


struct AboutTabView: View {
    enum AboutPath: Hashable {
        case url(URL?)
    }
    
    @State var path: [AboutPath] = []
    @ObservedObject private var notificationPreferences = NotificationPreferences.shared
    @Environment(\.openURL) var openURL
    
    var sections: [AboutViewSection] = AboutViewSection.allCases
    
    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    Toggle("Yeni YouTube videoları", isOn: $notificationPreferences.newVideos)
                    Toggle("Canlı yayınlar (Kick ve YouTube)", isOn: $notificationPreferences.liveStreams)
                } header: {
                    Text("Bildirim tercihleri")
                } footer: {
                    Text("Bildirim gelmiyorsa iPhone Ayarlar > Gelecek Bilimde > Bildirimler bölümünden izin verildiğini kontrol edin.")
                }
                .textCase(.none)
                .disabled(!notificationPreferences.hasChosen)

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

