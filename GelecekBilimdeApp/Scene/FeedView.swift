//
//  FeedView.swift
//  GelecekBilimdeApp
//
//  Tüm bilim içeriklerinin (makale, haber, yayın, video, etkinlik) filtreli akışı.
//

import SwiftUI

@MainActor
final class FeedViewModel: ObservableObject {

    @Published private(set) var items: [FeedItem] = []
    @Published private(set) var filters: FeedFilters?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published var query = FeedQuery()

    private var page = 1
    private var totalPages = 1
    private let api: FeedAPI

    init(api: FeedAPI = .shared) {
        self.api = api
    }

    var canLoadMore: Bool { page < totalPages && !isLoading }

    func loadFilters(force: Bool = false) async {
        guard filters == nil || force else { return }
        filters = try? await api.fetchFilters()
    }

    /// Ayarlarda kaynak, dergi, arXiv alanı ya da kişisel model değişince.
    func settingsChanged() async {
        query.excludedSources = Set(UserDefaults.standard.stringArray(forKey: FeedQuery.excludedSourcesKey) ?? [])
        await loadFilters(force: true)
        await reload()
    }

    func reload(force: Bool = false) async {
        page = 1
        totalPages = 1
        await load(page: 1, replacing: true, force: force)
    }

    func loadMoreIfNeeded(current item: FeedItem) async {
        guard canLoadMore, item.id == items.last?.id else { return }
        await load(page: page + 1, replacing: false)
    }

    private func load(page: Int, replacing: Bool, force: Bool = false) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await api.fetchFeed(query: query, page: page, forceRefresh: force,
                                                 sources: filters?.sources ?? [])
            self.page = result.pageNumber ?? page
            self.totalPages = result.totalPageCount ?? page
            items = replacing ? result.content : items + result.content.filter { new in
                !items.contains(where: { $0.id == new.id })
            }
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct FeedView: View {

    @StateObject private var viewModel = FeedViewModel()
    @State private var selectedItem: FeedItem?
    @State private var detailItem: FeedItem?
    @State private var showsSources = false

    var body: some View {
        Group {
            List {
                Section {
                    typeChips
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }

                if let message = viewModel.errorMessage, viewModel.items.isEmpty {
                    ContentUnavailableMessage(
                        systemImage: "wifi.exclamationmark",
                        title: "Akış yüklenemedi",
                        message: message
                    )
                } else if viewModel.items.isEmpty && !viewModel.isLoading {
                    if viewModel.query.forYou {
                        ContentUnavailableMessage(
                            systemImage: "sparkles",
                            title: InterestModel.shared.isEmpty ? "“Sana göre” henüz seni tanımıyor" : "Şu an ilgine uyan yeni içerik yok",
                            message: InterestModel.shared.isEmpty
                                ? "Yazıları açtıkça, indirdikçe ve “Daha fazla böyle” dedikçe öğrenir. Ayarlar > Kişisel akış ve Zotero'dan Zotero kitaplığını da içe aktarabilirsin."
                                : "Daha fazla içeriğe tepki verdikçe burası dolar."
                        )
                        .accessibilityIdentifier("for_you_empty")
                    } else {
                        ContentUnavailableMessage(
                            systemImage: "magnifyingglass",
                            title: "İçerik bulunamadı",
                            message: "Filtreleri değiştirmeyi deneyin."
                        )
                    }
                }

                ForEach(viewModel.items) { item in
                    FeedCard(item: item)
                        .contentShape(Rectangle())
                        .onTapGesture { open(item) }
                        .accessibilityAction { open(item) }
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .task { await viewModel.loadMoreIfNeeded(current: item) }
                }

                if viewModel.isLoading {
                    HStack { Spacer(); ProgressView(); Spacer() }
                        .listRowSeparator(.hidden)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Bilim Akışı")
            .searchable(text: $viewModel.query.search, prompt: "Akışta ara")
            .onSubmit(of: .search) { Task { await viewModel.reload() } }
            .refreshable { await viewModel.reload(force: true) }
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { filterMenu } }
            .sheet(item: $selectedItem) { item in
                NavigationStack {
                    WebView(url: item.url)
                        .navigationTitle(item.sourceName ?? "")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .navigationBarLeading) {
                                Button("Kapat") { selectedItem = nil }
                            }
                        }
                }
            }
            .navigationDestination(isPresented: Binding(
                get: { detailItem != nil },
                set: { if !$0 { detailItem = nil } }
            )) {
                if let item = detailItem { FeedDetailView(item: item) }
            }
            .sheet(isPresented: $showsSources) {
                FeedSourcesSheet(sources: (viewModel.filters?.sources ?? []).map(\.name), excluded: $viewModel.query.excludedSources)
            }
            .onChange(of: viewModel.query.excludedSources) { excluded in
                UserDefaults.standard.set(Array(excluded), forKey: FeedQuery.excludedSourcesKey)
            }
            .onChange(of: detailItem) { item in
                // Okuma sayfasında indirilen/silinen yayınlar ve verilen tepkiler listeye yansısın.
                if item == nil, viewModel.query.downloadedOnly || viewModel.query.forYou { Task { await viewModel.reload() } }
            }
            .onReceive(NotificationCenter.default.publisher(for: FeedSettings.changedNotification)) { _ in
                Task { await viewModel.settingsChanged() }
            }
            .task {
                await viewModel.loadFilters()
                if viewModel.items.isEmpty { await viewModel.reload() }
            }
            .onChange(of: viewModel.query.withoutSearch) { _ in
                // Filtre değişince yeniden yükle; arama metni yazılırken değil, gönderilince yüklenir.
                Task { await viewModel.reload() }
            }
            .onChange(of: viewModel.query.search) { search in
                // Arama temizlenince (iptal) tam listeye dön.
                if search.isEmpty { Task { await viewModel.reload() } }
            }
        }
    }

    /// Videolar ve etkinlikler doğrudan açılır; diğerleri önce uygulamanın okuma sayfasında.
    private func open(_ item: FeedItem) {
        if item.type == .video || item.type == .event {
            selectedItem = item
        } else {
            detailItem = item
        }
    }

    private var typeChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(title: "Tümü", isSelected: viewModel.query.type == nil && !viewModel.query.downloadedOnly && !viewModel.query.forYou) {
                    viewModel.query.downloadedOnly = false
                    viewModel.query.forYou = false
                    viewModel.query.type = nil
                }
                // Cihaza indirilen yayınlar (çevrim dışı da açılır).
                chip(title: "İndirilenler", isSelected: viewModel.query.downloadedOnly) {
                    viewModel.query.type = nil
                    viewModel.query.forYou = false
                    viewModel.query.downloadedOnly = true
                }
                ForEach(FeedItemType.allCases) { type in
                    chip(title: type.label, isSelected: viewModel.query.type == type && !viewModel.query.downloadedOnly && !viewModel.query.forYou) {
                        viewModel.query.downloadedOnly = false
                        viewModel.query.forYou = false
                        viewModel.query.type = type
                    }
                }
                // Sana göre: cihazdaki ilgi modeline göre sıralı.
                chip(title: "Sana göre", isSelected: viewModel.query.forYou) {
                    viewModel.query.downloadedOnly = false
                    viewModel.query.type = nil
                    viewModel.query.forYou = true
                }
                .accessibilityIdentifier("chip_for_you")
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    private func chip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .chip(bgColor: isSelected ? Color.accentColor : Color(.secondarySystemBackground))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var filterMenu: some View {
        Menu {
            Picker("Konu", selection: $viewModel.query.category) {
                Text("Tüm konular").tag(String?.none)
                ForEach(viewModel.filters?.categories ?? []) { option in
                    Text(option.label).tag(Optional(option.value))
                }
            }
            Picker("Dil", selection: $viewModel.query.language) {
                Text("Tüm diller").tag(String?.none)
                ForEach(viewModel.filters?.languages ?? []) { option in
                    Text(option.label).tag(Optional(option.value))
                }
            }
            if !(viewModel.filters?.sources ?? []).isEmpty {
                Button {
                    showsSources = true
                } label: {
                    Label(viewModel.query.excludedSources.isEmpty ? "Kaynaklar: Tümü" : "Kaynaklar: seçili", systemImage: "checklist")
                }
            }
            if viewModel.query.type == .event {
                Toggle("Sadece online", isOn: $viewModel.query.onlineOnly)
                Picker("Şehir", selection: $viewModel.query.city) {
                    Text("Tüm şehirler").tag(String?.none)
                    ForEach(viewModel.filters?.eventCities ?? [], id: \.self) { city in
                        Text(city).tag(Optional(city))
                    }
                }
            }
        } label: {
            Label("Filtreler", systemImage: hasActiveFilters
                  ? "line.3.horizontal.decrease.circle.fill"
                  : "line.3.horizontal.decrease.circle")
        }
    }

    private var hasActiveFilters: Bool {
        viewModel.query.category != nil || viewModel.query.language != nil
            || viewModel.query.city != nil || viewModel.query.onlineOnly || !viewModel.query.excludedSources.isEmpty
    }
}

/// Akış kartı. Görseli olan içerik üstte büyük görselli (Feeder benzeri), olmayan serif başlıklı
/// sade kart (Aftergleam benzeri). İkisinde de konu satırı, kaynak/zaman ve paylaş.
private struct FeedCard: View {
    let item: FeedItem

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let imageUrl = item.imageUrl {
                Color(.tertiarySystemFill)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay {
                        RemoteImage(url: imageUrl) { image in
                            image.resizable().aspectRatio(contentMode: .fill)
                        } placeholder: {
                            Color(.tertiarySystemFill)
                        }
                    }
                    .clipped()
                    .accessibilityHidden(true)
                content(serif: false)
            } else {
                content(serif: true)
            }
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("feed_card")
    }

    private func content(serif: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle().fill(item.notice == nil ? Color.accentColor : Color.orange).frame(width: 7, height: 7)
                Text(metaLine)
                    .lineLimit(1)
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(item.notice == nil ? Color.secondary : Color.orange)
            .accessibilityIdentifier("feed_meta")

            Text(item.title)
                .font(serif ? .system(.title3, design: .serif).weight(.semibold) : .headline)
                .foregroundStyle(.primary)
                .lineLimit(3)
                .accessibilityIdentifier("feed_title")

            if let reason = item.reason {
                Label("eşleşen: " + reason, systemImage: "sparkles")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color.gbSecondary)
                    .lineLimit(1)
                    .accessibilityIdentifier("feed_reason")
            }

            if serif, let summary = item.summary, !summary.isEmpty {
                Text(summary)
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .accessibilityIdentifier("feed_summary")
            }

            if let tags = item.tags, item.type == .paper, !tags.isEmpty {
                TagRow(tags: Array(tags.prefix(3)))
            }

            HStack(spacing: 8) {
                if !serif { SourceBadge(name: item.sourceName ?? "") }
                Text(sourceLine(withAuthor: serif))
                    .font(.footnote)
                    .foregroundStyle(item.type == .event ? Color.accentColor : .secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                ShareLink(item: item.url, subject: Text(item.title)) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Paylaş")
                .accessibilityIdentifier("feed_share")
            }
        }
        .padding(.top, 16)
        .padding(.leading, 18)
        .padding(.trailing, 8)
        .padding(.bottom, 6)
    }

    private var metaLine: String {
        [item.notice, item.categoryLabel, item.type.label].compactMap { $0 }.joined(separator: " · ")
    }

    private func sourceLine(withAuthor: Bool) -> String {
        if item.type == .event, let start = item.eventStartAt {
            let date = start.formatted(.dateTime.day().month(.wide).hour().minute().locale(Locale(identifier: "tr_TR")))
            let place = item.online == true ? "Çevrim içi" : (item.eventCity ?? "")
            return [date, place].filter { !$0.isEmpty }.joined(separator: " · ")
        }
        let relative = item.publishedAt == .distantPast ? nil
            : item.publishedAt.formatted(.relative(presentation: .named).locale(Locale(identifier: "tr_TR")))
        let author = withAuthor && item.author != item.sourceName ? item.author : nil
        return [author, item.sourceName, relative].compactMap { $0 }.joined(separator: " · ")
    }
}

/// Akış öğesinin okuma sayfası: serif başlık, yazarlar, künye, kaynağın akışta paylaştığı metin
/// (arXiv'de özetin tamamı, bazı dergilerde yazının tamamı) ve kaynağa giden düğmeler.
/// Akış içeriğinin okuma sayfası (Akış ve Kaydedilenler > Akış).
struct FeedDetailView: View {
    let item: FeedItem
    @State private var isSaved = false
    @State private var showsSource = false
    @State private var pdf: DownloadedPDF?
    @State private var isDownloading = false
    @State private var isDownloaded = false
    @State private var downloadFailed = false
    @State private var risFile: URL?
    @Environment(\.openURL) private var openURL

    private struct DownloadedPDF: Identifiable {
        let url: URL
        var id: URL { url }
    }

    private var canDownload: Bool { PaperStore.pdfURL(for: item.url) != nil || isDownloaded }

    private var body_: String? { item.content ?? item.summary }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text([item.notice, item.categoryLabel, item.type.label].compactMap { $0 }.joined(separator: " · "))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(item.notice == nil ? Color.secondary : Color.orange)

                Text(item.title)
                    .font(.system(size: 28, weight: .bold, design: .serif))
                    .textSelection(.enabled)
                    .accessibilityIdentifier("feed_detail_title")

                if let authors = item.authors ?? item.author, !authors.isEmpty {
                    Text(authors)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Text(sourceLine)
                    .font(.footnote.weight(.semibold))

                if let comment = item.comment, !comment.isEmpty {
                    Text(comment)
                        .font(.footnote.weight(.semibold))
                }

                if let tags = item.tags, !tags.isEmpty {
                    TagRow(tags: tags)
                }

                Divider().padding(.vertical, 4)

                if let imageUrl = item.imageUrl {
                    RemoteImage(url: imageUrl) { image in
                        image.resizable().aspectRatio(contentMode: .fit)
                    } placeholder: {
                        Color(.tertiarySystemFill).aspectRatio(16 / 9, contentMode: .fit)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                }

                if let text = body_, !text.isEmpty {
                    Text(text)
                        .font(.system(.body, design: .serif))
                        .lineSpacing(5)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("feed_detail_body")
                }

                if (body_?.count ?? 0) < 1500 && item.type != .paper {
                    Text("Bu, kaynağın akışında paylaştığı bölüm. Tamamı kaynağın sitesinde.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                ReactionBar(item: item)
                    .padding(.top, 8)

                HStack(spacing: 10) {
                    ShareLink(item: item.url, subject: Text(item.title)) {
                        Text("Paylaş").frame(maxWidth: .infinity)
                    }
                    if let ris = risFile {
                        ShareLink(item: ris) {
                            Text("Zotero").frame(maxWidth: .infinity)
                        }
                        .accessibilityIdentifier("feed_zotero")
                    }
                    Button { openURL(item.url) } label: {
                        Text("Tarayıcıda aç").frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .padding(.top, 8)

                if canDownload {
                    Button { downloadAndRead() } label: {
                        Group {
                            if isDownloading { ProgressView() }
                            else { Text(isDownloaded ? "Oku (indirildi)" : "İndir ve oku").fontWeight(.semibold) }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(isDownloading)
                    .accessibilityIdentifier("feed_download_button")


                    if isDownloaded {
                        Button("İndirileni sil", role: .destructive) {
                            PaperStore.delete(item)
                            isDownloaded = false
                        }
                        .font(.footnote)
                    }
                }

                if canDownload {
                    Button { showsSource = true } label: {
                        Text("Kaynağında oku").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .accessibilityIdentifier("feed_read_button")
                } else {
                    Button { showsSource = true } label: {
                        Text("Kaynağında oku").fontWeight(.semibold).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("feed_read_button")
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                // Sonra oku: Kaydedilenler > Akış'ta listelenir (Android 3.4.1 ile aynı).
                Button {
                    isSaved = ReadingList.toggle(item)
                    if isSaved { InterestModel.shared.noteSaved(item) }
                } label: {
                    Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel(isSaved ? "Kaydedilenlerden çıkar" : "Sonra oku")
                .accessibilityIdentifier("feed_save_button")
            }
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: item.url, subject: Text(item.title)) { Image(systemName: "square.and.arrow.up") }
                    .accessibilityLabel("Paylaş")
            }
        }
        .sheet(isPresented: $showsSource) {
            NavigationStack {
                WebView(url: item.url)
                    .navigationTitle(item.sourceName ?? "")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) { Button("Kapat") { showsSource = false } }
                    }
            }
        }
        .sheet(item: $pdf) { file in
            NavigationStack {
                PaperPDFView(url: file.url)
                    .ignoresSafeArea(edges: .bottom)
                    .navigationTitle(item.title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) { Button("Kapat") { pdf = nil } }
                        ToolbarItem(placement: .topBarTrailing) { ShareLink(item: file.url) { Image(systemName: "square.and.arrow.up") } }
                    }
            }
        }
        .alert("İndirilemedi", isPresented: $downloadFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("İnternet bağlantını kontrol et ya da kaynağında oku.")
        }
        .onAppear {
            isDownloaded = PaperStore.isDownloaded(item)
            isSaved = ReadingList.isSaved(item)
            // Açılan içerik: "Sana göre" için zayıf olumlu işaret (aynı içerik bir kez sayılır).
            InterestModel.shared.noteOpened(item)
            if risFile == nil { risFile = RisWriter.file([item], name: item.paperInfo ?? item.title) }
        }
        .accessibilityIdentifier("feed_detail")
    }

    private func downloadAndRead() {
        isDownloading = true
        Task {
            do {
                let wasDownloaded = PaperStore.isDownloaded(item)
                let file = try await PaperStore.download(item)
                if !wasDownloaded { InterestModel.shared.noteDownloaded(item) }
                isDownloaded = true
                pdf = DownloadedPDF(url: file)
            } catch {
                downloadFailed = true
            }
            isDownloading = false
        }
    }

    private var sourceLine: String {
        let date = item.publishedAt == .distantPast ? nil
            : item.publishedAt.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "tr_TR")))
        return [item.paperInfo, item.sourceName, date].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// Akışta görmek istenen kaynakların seçimi; seçim cihazda saklanır.
private struct FeedSourcesSheet: View {
    let sources: [String]
    @Binding var excluded: Set<String>
    @State private var draft: Set<String> = []
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button(draft.isEmpty ? "Tümünü kaldır" : "Tümünü seç") {
                        draft = draft.isEmpty ? Set(sources) : []
                    }
                }
                ForEach(sources, id: \.self) { source in
                    Toggle(source, isOn: Binding(
                        get: { !draft.contains(source) },
                        set: { if $0 { draft.remove(source) } else { draft.insert(source) } }
                    ))
                }
            }
            .navigationTitle("Kaynaklar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uygula") {
                        // Hepsi kapatılırsa akış boş kalmasın: tümü gösterilir.
                        excluded = draft.count >= sources.count ? [] : draft
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .onAppear { draft = excluded }
        .accessibilityIdentifier("feed_sources_sheet")
    }
}

/// "Daha az böyle / Daha fazla böyle": "Sana göre" akışı bunlardan öğrenir.
private struct ReactionBar: View {
    let item: FeedItem
    @State private var reaction = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("“Sana göre” akışı bunlardan öğrenir.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                button("Daha az böyle", systemImage: "hand.thumbsdown", value: -1, id: "feed_less")
                button("Daha fazla böyle", systemImage: "hand.thumbsup", value: 1, id: "feed_more")
            }
        }
        .onAppear { reaction = InterestModel.shared.reaction(for: item) }
    }

    private func button(_ title: String, systemImage: String, value: Int, id: String) -> some View {
        let selected = reaction == value
        return Button {
            // Aynı düğmeye yeniden basılırsa tepki geri alınır.
            reaction = selected ? 0 : value
            InterestModel.shared.react(item, reaction: reaction)
        } label: {
            Label(title, systemImage: selected ? systemImage + ".fill" : systemImage)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(selected ? Color.accentColor : Color.secondary)
        .controlSize(.large)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

/// Kaynağın etiketleri ("astro-ph.GA" gibi), GB mavisi küçük kapsüller.
private struct TagRow: View {
    let tags: [String]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(tags, id: \.self) { tag in
                    Text(tag)
                        .font(.caption.weight(.medium).monospaced())
                        .foregroundStyle(Color.gbSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.gbSecondary.opacity(0.12), in: Capsule())
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Etiketler: " + tags.joined(separator: ", "))
            .accessibilityIdentifier("feed_tags")
        }
    }
}

/// Kaynağın baş harfleri, kaynağa göre sabit renkli dairede ("Ars Technica" → "AT").
private struct SourceBadge: View {
    let name: String

    private static let colors: [Color] = [
        Color(red: 0.035, green: 0.408, blue: 0.510), Color(red: 0.0, green: 0.53, blue: 0.23),
        Color(red: 0.70, green: 0.15, blue: 0.12), Color(red: 0.40, green: 0.31, blue: 0.64),
        Color(red: 0.55, green: 0.31, blue: 0.0), Color(red: 0.0, green: 0.42, blue: 0.42),
        Color(red: 0.60, green: 0.25, blue: 0.38), Color(red: 0.23, green: 0.36, blue: 0.63)
    ]

    var body: some View {
        Text(initials)
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 22, height: 22)
            .background(Circle().fill(color))
            .accessibilityHidden(true)
    }

    private var initials: String {
        let words = name.split(whereSeparator: { " -&".contains($0) }).filter { $0.first?.isLetter == true || $0.first?.isNumber == true }
        let text: String
        if words.count >= 2 { text = String(words[0].prefix(1) + words[1].prefix(1)) }
        else if let first = words.first { text = String(first.prefix(2)) }
        else { text = "?" }
        return text.uppercased(with: Locale(identifier: "tr_TR"))
    }

    /// Kalıcı (çalıştırmalar arasında değişmeyen) basit karma: String.hashValue her açılışta değişir.
    private var color: Color {
        let sum = name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7fffffff }
        return Self.colors[sum % Self.colors.count]
    }
}

/// iOS 16 uyumlu boş durum görünümü (ContentUnavailableView iOS 17+).
private struct ContentUnavailableMessage: View {
    let systemImage: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text(title).font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .listRowSeparator(.hidden)
    }
}

#Preview {
    FeedView()
}
