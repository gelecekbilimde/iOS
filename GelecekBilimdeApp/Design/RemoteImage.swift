//
//  RemoteImage.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 10/12/2023.
//

import SwiftUI
import Nuke
import NukeUI

public struct RemoteImage<Content: View, Placeholder: View>: View {

    let url: URL?
    let content: (Image) -> Content
    let placeholder: () -> Placeholder

    public init(
        url: URL?,
        @ViewBuilder content: @escaping (Image) -> Content,
        @ViewBuilder placeholder: @escaping () -> Placeholder
    ) {
        self.url = url
        self.content = content
        self.placeholder = placeholder
    }

    public var body: some View {
        LazyImage(
            url: url,
            transaction: .init(animation: .easeInOut)) { state in
            if let image = state.image {
                self.content(image.resizable())
            } else {
                self.placeholder()
            }
        }
    }
}

public extension RemoteImage where Content == Image {
    init(
        url: URL?,
        @ViewBuilder placeholder: @escaping () -> Placeholder
    ) {
        self.url = url
        self.content = { $0 }
        self.placeholder = placeholder
    }
}
