//
//  PersonalFeedView.swift
//  GelecekBilimdeApp
//
//  Kişisel akış: "Sana göre" modelinin durumu, Zotero kitaplığını içe aktarma (BibTeX / RIS),
//  indirilen yayınları Zotero'ya aktarma (RIS) ve modeli sıfırlama. Android'deki PersonalFeedActivity.
//

import SwiftUI
import UniformTypeIdentifiers

struct PersonalFeedView: View {
    @State private var learned = InterestModel.shared.learned
    @State private var reacted = InterestModel.shared.reacted
    @State private var importing = false
    @State private var importResult: String?
    @State private var confirmReset = false
    @State private var risFile: URL?
    private static let maxBytes = 20 * 1024 * 1024

    var body: some View {
        List {
            Section {
                Text("Akış'taki “Sana göre” sekmesi, içerikleri ilgine göre sıralar. Hesap ve sunucu yok; her şey bu cihazda kalır.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section {
                Button {
                    importing = true
                } label: {
                    Label(".bib ya da .ris dosyası seç", systemImage: "tray.and.arrow.down")
                }
                .accessibilityIdentifier("personal_import")
                if let importResult {
                    Text(importResult).font(.footnote).accessibilityIdentifier("personal_import_result")
                }
            } header: {
                Text("Kitaplığını içe aktar")
            } footer: {
                Text("Zotero'dan BibTeX (.bib) ya da RIS (.ris) olarak dışa aktardığın dosya. Okumayı seçtiğin yayınlar, uygulamanın tahmin edebileceği her şeyden güçlü bir işarettir.")
            }

            Section {
                if let risFile {
                    ShareLink(item: risFile) {
                        Label("İndirilenleri dışa aktar (.ris)", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("personal_export")
                } else {
                    Label("Henüz indirilmiş yayın yok.", systemImage: "square.and.arrow.up")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Zotero'ya aktar")
            } footer: {
                Text("İndirdiğin yayınların künyesini tek bir .ris dosyası olarak dışa aktarır; Zotero bu dosyayı içe aktarır. Tek bir içeriği okuma sayfasındaki Zotero düğmesiyle gönderebilirsin.")
            }

            Section("Model") {
                Text(learned == 0
                     ? "Henüz bir şey öğrenmedi. Yazıları açtıkça, indirdikçe ve “Daha fazla böyle / Daha az böyle” dedikçe öğrenir."
                     : "\(learned) içerikten öğrendi; \(reacted) tanesine tepki verdin. Kalanı açtıkların, indirdiklerin ve içe aktardıkların.")
                    .font(.subheadline)
                    .accessibilityIdentifier("personal_model_stats")
                Button("Modeli sıfırla", role: .destructive) { confirmReset = true }
                    .disabled(learned == 0)
            }
        }
        .navigationTitle("Kişisel akış")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            let papers = PaperStore.list()
            risFile = papers.isEmpty ? nil : RisWriter.file(papers, name: "gelecekbilimde-indirilenler")
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data, .text, .plainText]) { result in
            guard case .success(let url) = result else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let handle = try? FileHandle(forReadingFrom: url) else {
                importResult = "Dosya okunamadı."
                return
            }
            // Çok büyük dosyalarda belleği korumak için en fazla 20 MB okunur.
            let data = (try? handle.read(upToCount: Self.maxBytes)) ?? Data()
            try? handle.close()
            let text = String(decoding: data, as: UTF8.self)
            let count = InterestModel.shared.importLibrary(text)
            if count > 0 { FeedSettings.changed() }
            importResult = count > 0 ? "\(count) yayın içe aktarıldı."
                : "Dosyada yeni yayın bulunamadı. BibTeX (.bib) ya da RIS (.ris) dışa aktarımı olmalı."
            refresh()
        }
        .confirmationDialog("Model sıfırlansın mı?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Sıfırla", role: .destructive) {
                InterestModel.shared.reset()
                FeedSettings.changed()
                importResult = nil
                refresh()
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Öğrenilen her şey ve verdiğin tepkiler silinir. İndirdiğin yayınlar silinmez.")
        }
        .accessibilityIdentifier("personal_feed_screen")
    }

    private func refresh() {
        learned = InterestModel.shared.learned
        reacted = InterestModel.shared.reacted
    }
}
