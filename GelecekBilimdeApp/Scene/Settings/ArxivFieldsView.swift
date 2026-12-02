//
//  ArxivFieldsView.swift
//  GelecekBilimdeApp
//
//  Ayarlar > arXiv alanları: gruplu (Fizik, Biyoloji, Bilgisayar bilimi…) ve aranabilir liste. Her alan arXiv
//  koduyla görünür ("Gök adaları · astro-ph.GA"). Android 3.4.1'deki ekranla aynı gruplar ve arama kuralları.
//

import SwiftUI

struct ArxivFieldsView: View {
    @Binding var selected: Set<String>
    @State private var query = ""

    private var groups: [ArxivFields.Group] { ArxivFields.search(query) }

    var body: some View {
        List {
            Section {
                if selected.isEmpty {
                    Text("Seçim yok: varsayılan alanlar gösterilir.")
                        .foregroundStyle(.secondary)
                } else {
                    // Seçilenler kodlarıyla; dokununca kaldırılır.
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ArxivFields.all.filter { selected.contains($0.code) }) { field in
                                Button { selected.remove(field.code) } label: {
                                    Label(field.code, systemImage: "xmark")
                                        .labelStyle(.titleAndIcon)
                                        .font(.footnote.weight(.semibold))
                                }
                                .buttonStyle(.bordered)
                                .accessibilityLabel("\(field.display), kaldır")
                            }
                        }
                    }
                    .accessibilityIdentifier("arxiv_selected")
                    Button("Tümünü kaldır", role: .destructive) { selected = [] }
                }
            } header: {
                Text(selected.isEmpty ? "Seçili alanlar" : "\(selected.count) seçili")
            }

            ForEach(groups) { group in
                Section {
                    ForEach(group.fields) { field in
                        Button {
                            if selected.contains(field.code) { selected.remove(field.code) } else { selected.insert(field.code) }
                        } label: {
                            HStack {
                                Text(field.display).foregroundStyle(.primary)
                                Spacer()
                                if selected.contains(field.code) {
                                    Image(systemName: "checkmark").foregroundStyle(.tint).fontWeight(.semibold)
                                }
                            }
                        }
                        .accessibilityLabel(field.display)
                        .accessibilityAddTraits(selected.contains(field.code) ? .isSelected : [])
                    }
                } header: {
                    HStack {
                        Text(group.name)
                        Spacer()
                        Text(group.summary(selected))
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("arxiv_group_\(group.name)")
                }
            }

            if groups.isEmpty {
                Text("“\(query)” ile eşleşen alan yok.")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("arxiv_no_match")
            }

            Section {
            } footer: {
                Text("Seçtiğin alanlar Akış'taki arXiv içeriğini ve yeni yayın bildirimlerini belirler.")
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Alan, kod ya da konu ara")
        .navigationTitle("arXiv alanları")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("arxiv_fields_screen")
    }
}
