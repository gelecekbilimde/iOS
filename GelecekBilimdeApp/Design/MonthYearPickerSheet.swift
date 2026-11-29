//
//  MonthYearPickerSheet.swift
//  GelecekBilimdeApp
//
//  Created by Melih Atalay on 9.07.2024.
//

import SwiftUI

struct MonthYearPickerSheet: View {
    
    @Binding var bindedDate: Date?
    let title: String
    @State private var selectedMonth: Int
    @State private var selectedYear: Int
    @Environment(\.dismiss) var dismiss
    
    private let months = Array(1...12)
    private let years = Array(2000...Calendar.current.component(.year, from: Date()))
    
    init(
        date: Binding<Date?>,
        title: String
    ) {
        self._bindedDate = date
        self.title = title
        let initialDate = date.wrappedValue ?? Date()
        self._selectedMonth = State(initialValue: Calendar.current.component(.month, from: initialDate))
        self._selectedYear = State(initialValue: Calendar.current.component(.year, from: initialDate))
    }
    
    var body: some View {
        NavigationView {
            
            HStack(spacing: 8) {
                VStack (spacing:2){
                    Text("Ay")
                    Picker(selection: $selectedMonth, label:
                            Text("Month")) {
                        ForEach(months, id: \.self) { month in
                            Text("\(month)").tag(month)
                            
                        }
                        
                        
                    }
                    
                    .pickerStyle(WheelPickerStyle())
                    .labelsHidden()
                }
                
               
                VStack(spacing:2) {
                    Text("Yıl")
                    Picker(selection: $selectedYear, label: Text("Year")) {
                        ForEach(years, id: \.self) { year in
                            Text(String(format: "%02d", year))
                        }
                    }
                    .pickerStyle(WheelPickerStyle())
                    .labelsHidden()
                }
                
                
                
          
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: {
                        if let month = Calendar.current.date(from: DateComponents(year: selectedYear, month: selectedMonth)) {
                            bindedDate = month
                        }
                        dismiss()
                    }, label: {
                        Text("Kaydet")
                    })
                }
                
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: {
                        bindedDate = nil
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
    MonthYearPickerSheet(date: .constant(Date()), title: "Select a month and year")
}


