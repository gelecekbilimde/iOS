//
//  Chip.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI

struct ChipModifier: ViewModifier {
    
    let bgColor: Color
    
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(bgColor)
            .clipShape(Capsule())
    }
}

extension View {
    func chip(bgColor: Color = .blue) -> some View {
        self.modifier(ChipModifier(bgColor: bgColor))
    }
}

#Preview {
    Text("Hello world")
        .chip()
}
