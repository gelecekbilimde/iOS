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

    func loadFilters() async {
        guard filters == nil else { return }
        filters = try? await api.fetchFilters()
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
            let result = try await api.fetchFeed(query: query, page: page, forceRefresh: force)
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
                    ContentUnavailableMessage(
                        systemImage: "magnifyingglass",
                        title: "İçerik bulunamadı",
                        message: "Filtreleri değiştirmeyi deneyin."
                    )
                }

                ForEach(viewModel.items) { item in
                    FeedCard(item: item)
                        .contentShape(Rectangle())
                        .onTapGesture { selectedItem = item }
                        .accessibilityAction { selectedItem = item }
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

    private var typeChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(title: "Tümü", isSelected: viewModel.query.type == nil) {
                    viewModel.query.type = nil
                }
                ForEach(FeedItemType.allCases) { type in
                    chip(title: type.label, isSelected: viewModel.query.type == type) {
                        viewModel.query.type = type
                    }
                }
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
            || viewModel.query.city != nil || viewModel.query.onlineOnly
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
            .foregroundStyle(item.notice == nil ? Color.accentColor : Color.orange)
            .accessibilityIdentifier("feed_meta")

            Text(item.title)
                .font(serif ? .system(.title3, design: .serif).weight(.semibold) : .headline)
                .foregroundStyle(.primary)
                .lineLimit(3)
                .accessibilityIdentifier("feed_title")

            if serif, let summary = item.summary, !summary.isEmpty {
                Text(summary)
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .accessibilityIdentifier("feed_summary")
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
