//
//  DatePickerSheet.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 17/12/2023.
//

import SwiftUI

struct DatePickerSheet: View {
    
    @Binding var bindedDate: Date?
    let title: String
    @State var internalDate: Date
    @Environment(\.dismiss) var dismiss
    
    init(
        date: Binding<Date?>,
        title: String
    ) {
        self._bindedDate = date
        self.title = title
        self._internalDate = .init(initialValue: date.wrappedValue ?? Date())
    }
    
    var dateRange: ClosedRange<Date> {
        let calendar = Calendar.current
        let startComponent = Date.now
        let endComponent =  DateComponents(year: 2000, month: 1, day: 1)
        return calendar.date(from: endComponent)!...startComponent 
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 8) {
                DatePicker(
                    "Tarih secin",
                    selection: $internalDate,
                    in: dateRange,
                    displayedComponents: .date)
                .datePickerStyle(.wheel)
                .labelsHidden()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: {
                        //
                        bindedDate = internalDate
                        dismiss()
                    }, label: {
                        Text("Kaydet")
                    })
                }
                
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: {
                        //
                        bindedDate = Date()
                        dismiss()
                    }, label: {
                        Text("Temizle")
                    })
                }
            }
        }
        .presentationDetents([.height(260)])
    }
}

#Preview {
    DatePickerSheet(date: .constant(Date()), title: "Select a date")
}
