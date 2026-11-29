//
//  View+Extensions.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 16/12/2023.
//

import SwiftUI

extension View {
    
    @ViewBuilder func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
           if condition {
               transform(self)
           } else {
               self
           }
       }
}
