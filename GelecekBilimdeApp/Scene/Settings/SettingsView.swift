//
//  SettingsView.swift
//  GelecekBilimdeApp
//
//  Ayarlar: sekmelerin sağ üstündeki dişli düğmesinden açılır. Görünüm, Akış (kaynaklar, DergiPark, arXiv,
//  kişisel akış ve Zotero), Bildirimler, Yedekle / geri yükle ve Uygulama hakkında. Android'deki Ayarlar ile aynı.
//

import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var notifications = NotificationPreferences.shared
    @AppStorage(AppTheme.storageKey) private var theme: AppTheme = .system

    @State private var excludedSources = Set(UserDefaults.standard.stringArray(forKey: FeedQuery.excludedSourcesKey) ?? [])
    @State private var arxivFields = ArxivFields.selected()
    @State private var enabledJournals = Set(DergiPark.enabled().map(\.slug))
    @State private var paperNotify = ArxivFields.notify()
    @State private var notifySources = ArxivFields.notifySources()
    @State private var notifyTopics = ArxivFields.notifyTopics()
    @State private var notificationDenied = false

    @State private var exporting = false
    @State private var backupDocument: BackupDocument?
    @State private var importing = false
    @State private var pendingRestore: Data?
    @State private var message: String?
    @State private var showsCrashLog = false
    @State private var autoBackup = AutoBackup.isEnabled()
    /// Tek bir fileImporter hem Geri yükle hem de otomatik yedek klasörü için kullanılır: aynı ekranda
    /// ikinci bir fileImporter (özellikle List satırına bağlı olan) iOS'ta açılmıyor.
    @State private var importsBackupFolder = false
    @State private var autoBackupStatus = SettingsView.currentAutoBackupStatus()

    private var sourceNames: [String] { RssSources.current().map(\.name) }
    private var paperSourceNames: [String] { ArxivFields.paperSources().map(\.name) }

    var body: some View {
        NavigationStack {
            List {
                Section("Görünüm") {
                    Picker(selection: $theme) {
                        ForEach(AppTheme.allCases) { Text($0.title).tag($0) }
                    } label: {
                        Label("Tema", systemImage: "circle.lefthalf.filled")
                    }
                    .accessibilityIdentifier("setting_theme")
                }

                Section("Akış") {
                    NavigationLink {
                        MultiSelectView(title: "Kaynaklar",
                                        options: sourceNames.map { SelectOption(id: $0, label: $0) },
                                        selected: Binding(
                                            get: { Set(sourceNames).subtracting(excludedSources) },
                                            set: { picked in
                                                // Hepsi kapatılırsa akış boş kalmasın: tümü gösterilir.
                                                excludedSources = picked.isEmpty ? [] : Set(sourceNames).subtracting(picked)
                                                UserDefaults.standard.set(Array(excludedSources), forKey: FeedQuery.excludedSourcesKey)
                                                FeedSettings.changed()
                                            }))
                    } label: {
                        SettingRow(title: "Kaynaklar", systemImage: "checklist", summary: sourcesSummary)
                    }
                    .accessibilityIdentifier("setting_sources")

                    NavigationLink {
                        DergiParkView(enabled: $enabledJournals)
                    } label: {
                        SettingRow(title: "DergiPark dergileri", systemImage: "books.vertical",
                                   summary: "\(enabledJournals.count) / \(DergiPark.journals().count) dergi · bağlantıyla dergi ekleyebilirsin")
                    }
                    .accessibilityIdentifier("setting_dergipark")

                    NavigationLink {
                        MultiSelectView(title: "arXiv alanları",
                                        options: ArxivFields.all.map { SelectOption(id: $0.code, label: "\($0.label) · \($0.code)") },
                                        selected: Binding(get: { arxivFields }, set: { picked in
                                            arxivFields = picked
                                            ArxivFields.setSelected(picked)
                                        }),
                                        footer: "Seçim yoksa varsayılan alanlar gösterilir. Seçtiğin alanlar yeni yayın bildirimlerini de belirler.")
                    } label: {
                        SettingRow(title: "arXiv alanları", systemImage: "atom", summary: arxivSummary)
                    }
                    .accessibilityIdentifier("setting_arxiv")

                    NavigationLink {
                        PersonalFeedView()
                    } label: {
                        SettingRow(title: "Kişisel akış ve Zotero", systemImage: "person.crop.circle.badge.checkmark",
                                   summary: "“Sana göre” sıralaması, Zotero içe ve dışa aktarma, model")
                    }
                    .accessibilityIdentifier("setting_personal")
                }

                Section {
                    Toggle(isOn: $notifications.newArticles) { Label("Yeni yazılar", systemImage: "doc.text") }
                    Toggle(isOn: $notifications.newVideos) { Label("Yeni YouTube videoları", systemImage: "play.rectangle") }
                    Toggle(isOn: $notifications.liveStreams) { Label("Canlı yayınlar (Kick ve YouTube)", systemImage: "dot.radiowaves.left.and.right") }
                        .accessibilityIdentifier("setting_site_notifications")
                    Toggle(isOn: Binding(get: { paperNotify }, set: { enabled in
                        paperNotify = enabled
                        Task {
                            let granted = await NewPapers.enable(enabled)
                            notificationDenied = enabled && !granted
                        }
                    })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("Yeni bilimsel yayınlar", systemImage: "graduationcap")
                            Text("Seçtiğin kaynak ve konularda yeni yayın çıkınca").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("setting_paper_notify")
                    if paperNotify {
                        NavigationLink {
                            MultiSelectView(title: "Bildirim kaynakları",
                                            options: paperSourceNames.map { SelectOption(id: $0, label: $0) },
                                            selected: Binding(get: { notifySources.isEmpty ? Set(paperSourceNames) : notifySources },
                                                              set: { picked in
                                                                  notifySources = picked.count >= paperSourceNames.count ? [] : picked
                                                                  ArxivFields.setNotifySources(notifySources)
                                                              }))
                        } label: {
                            SettingRow(title: "Bildirim kaynakları", systemImage: "tray.full",
                                       summary: notifySources.isEmpty ? "Tüm yayın kaynakları (\(paperSourceNames.count))" : "\(notifySources.count) kaynak")
                        }
                        .accessibilityIdentifier("setting_notify_sources")
                        NavigationLink {
                            MultiSelectView(title: "Bildirim konuları",
                                            options: RssCategory.allCases.map { SelectOption(id: $0.rawValue, label: $0.label) },
                                            selected: Binding(get: { notifyTopics.isEmpty ? Set(RssCategory.allCases.map(\.rawValue)) : notifyTopics },
                                                              set: { picked in
                                                                  notifyTopics = picked.count >= RssCategory.allCases.count ? [] : picked
                                                                  ArxivFields.setNotifyTopics(notifyTopics)
                                                              }))
                        } label: {
                            SettingRow(title: "Bildirim konuları", systemImage: "tag", summary: topicsSummary)
                        }
                        .accessibilityIdentifier("setting_notify_topics")
                    }
                } header: {
                    Text("Bildirimler")
                } footer: {
                    Text(notificationDenied
                         ? "Bildirim izni verilmemiş. iPhone Ayarlar > Gelecek Bilimde > Bildirimler bölümünden izin ver."
                         : "Yeni yayınlara iOS'un uygun gördüğü zamanlarda, günde birkaç kez bakılır. Bildirim gelmiyorsa iPhone Ayarlar > Gelecek Bilimde > Bildirimler bölümünden izni kontrol et.")
                }

                Section {
                    Button {
                        do {
                            backupDocument = BackupDocument(data: try BackupManager.export())
                            exporting = true
                        } catch {
                            message = "Yedek hazırlanamadı."
                        }
                    } label: {
                        SettingRow(title: "Yedekle", systemImage: "square.and.arrow.up.on.square",
                                   summary: "Ayarlar, kişisel akış modeli ve Kaydedilenler tek bir dosyada. Başka bir telefona taşıyıp geri yükleyebilirsin.")
                    }
                    .accessibilityIdentifier("setting_backup")
                    Button {
                        importsBackupFolder = false
                        importing = true
                    } label: {
                        SettingRow(title: "Geri yükle", systemImage: "arrow.down.doc",
                                   summary: "Yedek dosyasını seç. Ayarlar ve model yedektekiyle değişir; Kaydedilenler birleştirilir.")
                    }
                    .accessibilityIdentifier("setting_restore")
                    Toggle(isOn: Binding(get: { autoBackup }, set: { enabled in
                        if enabled {
                            importsBackupFolder = true
                            importing = true
                        } else {
                            AutoBackup.disable()
                            autoBackup = false
                        }
                    })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("Otomatik yedekle", systemImage: "clock.arrow.circlepath")
                            Text(autoBackup ? autoBackupStatus : "Seçtiğin klasöre (ör. iCloud Drive) her gün yedek yazılır; uygulama silinse de kalır.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("setting_auto_backup")
                    if autoBackup {
                        Button {
                            message = AutoBackup.runNow() ? "Yedek yazıldı." : "Yedek yazılamadı. Klasörü yeniden seç."
                            autoBackupStatus = Self.currentAutoBackupStatus()
                        } label: {
                            SettingRow(title: "Şimdi yedekle", systemImage: "arrow.clockwise",
                                       summary: "Otomatik yedeği hemen \(AutoBackup.fileName) dosyasına yazar.")
                        }
                        .accessibilityIdentifier("setting_auto_backup_now")
                    }
                } header: {
                    Text("Yedekle ve geri yükle")
                }

                Section("Uygulama") {
                    Button {
                        showsCrashLog = true
                    } label: {
                        SettingRow(title: "Hata günlüğü", systemImage: "ladybug",
                                   summary: CrashLog.shared.entries().isEmpty
                                       ? "Kayıt yok. Uygulama çökerse ayrıntılar yalnızca bu cihazda saklanır; hiçbir şey kendiliğinden gönderilmez."
                                       : "\(CrashLog.shared.entries().count) çökme kaydı. Görüp istersen bize gönderebilirsin.")
                    }
                    .accessibilityIdentifier("setting_crash_log")
                    NavigationLink {
                        AppInfoView()
                    } label: {
                        SettingRow(title: "Uygulama hakkında", systemImage: "info.circle", summary: "Sürüm, geliştiriciler, kaynak kodu")
                    }
                    .accessibilityIdentifier("setting_about")
                }
            }
            .navigationTitle("Ayarlar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Bitti") { dismiss() }.fontWeight(.semibold)
                }
            }
            .fileExporter(isPresented: $exporting, document: backupDocument, contentType: .json,
                          defaultFilename: BackupManager.fileName()) { result in
                if case .success = result { message = "Yedek kaydedildi." }
                else if case .failure = result { message = "Yedek kaydedilemedi." }
            }
            .fileImporter(isPresented: $importing,
                          allowedContentTypes: importsBackupFolder ? [.folder] : [.json, .data]) { result in
                if importsBackupFolder {
                    importsBackupFolder = false
                    guard case .success(let folder) = result else { return }
                    if !AutoBackup.enable(folder: folder) { message = "Bu klasöre yedek yazılamadı. Başka bir klasör seç." }
                    autoBackupStatus = Self.currentAutoBackupStatus()
                    autoBackup = AutoBackup.isEnabled()
                    return
                }
                guard case .success(let url) = result else { return }
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                guard let data = try? Data(contentsOf: url), data.count <= 50 * 1024 * 1024 else {
                    message = "Dosya okunamadı."
                    return
                }
                pendingRestore = data
            }
            .confirmationDialog("Yedek geri yüklensin mi?", isPresented: Binding(
                get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } }
            ), titleVisibility: .visible) {
                Button("Geri yükle") { restore() }
                Button("Vazgeç", role: .cancel) { pendingRestore = nil }
            } message: {
                Text("Ayarlar ve kişisel akış modeli yedektekiyle değişir; Kaydedilenler birleştirilir.")
            }
            .sheet(isPresented: $showsCrashLog) { CrashLogView() }
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("Tamam", role: .cancel) {}
            }
        }
        .accessibilityIdentifier("settings_screen")
    }

    private static func currentAutoBackupStatus() -> String {
        AutoBackup.status(folderName: AutoBackup.folderName(), last: AutoBackup.lastBackup(), failed: AutoBackup.lastFailed())
    }

    private func restore() {
        guard let data = pendingRestore else { return }
        pendingRestore = nil
        do {
            let summary = try BackupManager.restore(data)
            excludedSources = Set(UserDefaults.standard.stringArray(forKey: FeedQuery.excludedSourcesKey) ?? [])
            arxivFields = ArxivFields.selected()
            enabledJournals = Set(DergiPark.enabled().map(\.slug))
            paperNotify = ArxivFields.notify()
            notifySources = ArxivFields.notifySources()
            notifyTopics = ArxivFields.notifyTopics()
            var parts = ["\(summary.settings) ayar"]
            if summary.bookmarks > 0 { parts.append("\(summary.bookmarks) kaydedilen yazı") }
            if summary.model { parts.append("kişisel akış modeli") }
            message = "Geri yüklendi: " + parts.joined(separator: ", ") + "."
        } catch {
            message = error.localizedDescription
        }
    }

    private var sourcesSummary: String {
        let all = sourceNames.count
        let shown = all - excludedSources.intersection(sourceNames).count
        return shown == all ? "Tümü (\(all))" : "\(shown) / \(all) kaynak"
    }

    private var arxivSummary: String {
        let labels = ArxivFields.all.filter { arxivFields.contains($0.code) }.map(\.label)
        return labels.isEmpty ? "Varsayılan: uzay, kuantum, biyoloji, yapay zekâ, matematik" : labels.joined(separator: ", ")
    }

    private var topicsSummary: String {
        notifyTopics.isEmpty ? "Tüm konular"
            : RssCategory.allCases.filter { notifyTopics.contains($0.rawValue) }.map(\.label).joined(separator: ", ")
    }
}

/// Hata günlüğü: kayıtlar gösterilir; göndermek kullanıcının seçimidir.
struct CrashLogView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var entries = CrashLog.shared.entries()

    private var text: String { entries.joined(separator: CrashLog.separator) }

    var body: some View {
        NavigationStack {
            Group {
                if entries.isEmpty {
                    Text("Kayıt yok. Uygulama çökerse hatanın türü ve kod adresleri yalnızca bu cihazda saklanır; kişisel bilgi yazılmaz ve hiçbir şey kendiliğinden gönderilmez.")
                        .foregroundStyle(.secondary)
                        .padding()
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .accessibilityIdentifier("crash_log_empty")
                } else {
                    ScrollView {
                        Text(text)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityIdentifier("crash_log_text")
                }
            }
            .navigationTitle("Hata günlüğü")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Kapat") { dismiss() } }
                if !entries.isEmpty {
                    ToolbarItemGroup(placement: .bottomBar) {
                        Button("Sil", role: .destructive) {
                            CrashLog.shared.clear()
                            entries = []
                        }
                        Spacer()
                        ShareLink(item: text, subject: Text("Gelecek Bilimde iOS hata günlüğü")) {
                            Label("Gönder", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
        }
    }
}

/// Başlık, simge ve altında açıklama.
struct SettingRow: View {
    let title: String
    let systemImage: String
    let summary: String

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(.primary)
                Text(summary).font(.caption).foregroundStyle(.secondary).lineLimit(3)
            }
        } icon: {
            Image(systemName: systemImage)
        }
    }
}

struct SelectOption: Identifiable {
    let id: String
    let label: String
}

/// Çoklu seçim listesi; değişiklik anında kaydedilir.
struct MultiSelectView: View {
    let title: String
    let options: [SelectOption]
    @Binding var selected: Set<String>
    var footer: String? = nil

    var body: some View {
        List {
            Section {
                Button(selected.isEmpty ? "Tümünü seç" : "Tümünü kaldır") {
                    selected = selected.isEmpty ? Set(options.map(\.id)) : []
                }
            }
            Section {
                ForEach(options) { option in
                    Button {
                        if selected.contains(option.id) { selected.remove(option.id) } else { selected.insert(option.id) }
                    } label: {
                        HStack {
                            Text(option.label).foregroundStyle(.primary)
                            Spacer()
                            if selected.contains(option.id) {
                                Image(systemName: "checkmark").foregroundStyle(.tint).fontWeight(.semibold)
                            }
                        }
                    }
                    .accessibilityAddTraits(selected.contains(option.id) ? .isSelected : [])
                }
            } footer: {
                if let footer { Text(footer) }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// DergiPark dergileri: seç, bağlantıyla dergi ekle, eklediğini sil.
struct DergiParkView: View {
    @Binding var enabled: Set<String>
    @State private var journals = DergiPark.journals()
    @State private var input = ""
    @State private var adding = false
    @State private var error: String?

    private var customSlugs: Set<String> { Set(DergiPark.custom().map(\.slug)).subtracting(DergiPark.curated.map(\.slug)) }

    var body: some View {
        List {
            Section {
                HStack {
                    TextField("Dergi adresi ya da kısa adı (ör. tjaa)", text: $input)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .submitLabel(.done)
                        .onSubmit(add)
                        .accessibilityIdentifier("dergipark_input")
                    if adding {
                        ProgressView()
                    } else {
                        Button("Dergi ekle", action: add)
                            .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty)
                            .accessibilityIdentifier("dergipark_add")
                    }
                }
            } footer: {
                Text(error ?? "DergiPark'taki herhangi bir derginin adresini yapıştır; derginin güncel sayısı Akış'a bilimsel yayın olarak eklenir.")
                    .foregroundStyle(error == nil ? Color.secondary : Color.red)
            }
            Section("Dergiler") {
                ForEach(journals) { journal in
                    Toggle(journal.name, isOn: Binding(
                        get: { enabled.contains(journal.slug) },
                        set: { on in
                            if on { enabled.insert(journal.slug) } else { enabled.remove(journal.slug) }
                            DergiPark.setEnabled(enabled)
                        }))
                    .swipeActions {
                        if customSlugs.contains(journal.slug) {
                            Button("Sil", role: .destructive) {
                                DergiPark.removeCustom(journal.slug)
                                reload()
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("DergiPark dergileri")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("dergipark_screen")
    }

    private func add() {
        guard let slug = DergiPark.slug(from: input) else {
            error = "Bu bir DergiPark dergi adresi değil."
            return
        }
        adding = true
        error = nil
        Task {
            if let journal = await DergiPark.lookup(slug) {
                DergiPark.addCustom(journal)
                input = ""
                reload()
            } else {
                error = "Bu adreste DergiPark dergisi bulunamadı."
            }
            adding = false
        }
    }

    private func reload() {
        journals = DergiPark.journals()
        enabled = Set(DergiPark.enabled().map(\.slug))
    }
}
