//
//  StyledList.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI

struct StyledList<Content: View>: View {
    
    let content: () -> Content
    
    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }
    
    var body: some View {
        List {
            content()
                .listRowSeparator(.hidden)
                .listSectionSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(.init(top: 0, leading: 16, bottom: 0, trailing: 16))
        }
        .listStyle(.plain)
        .listBackground(Color.clear)
    }
}

public extension View {

    @ViewBuilder
    func listBackground(_ color: Color) -> some View {
        if #available(iOS 16, *) {
            self.scrollContentBackground(.hidden)
                .background(color)
        } else {
            self
        }
    }
}

