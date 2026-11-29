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

    func reload() async {
        page = 1
        totalPages = 1
        await load(page: 1, replacing: true)
    }

    func loadMoreIfNeeded(current item: FeedItem) async {
        guard canLoadMore, item.id == items.last?.id else { return }
        await load(page: page + 1, replacing: false)
    }

    private func load(page: Int, replacing: Bool) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await api.fetchFeed(query: query, page: page)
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
        NavigationStack {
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
                    Button {
                        selectedItem = item
                    } label: {
                        FeedRow(item: item)
                    }
                    .buttonStyle(.plain)
                    .task { await viewModel.loadMoreIfNeeded(current: item) }
                }

                if viewModel.isLoading {
                    HStack { Spacer(); ProgressView(); Spacer() }
                        .listRowSeparator(.hidden)
                }
            }
            .listStyle(.plain)
            .navigationTitle("Bilim Akışı")
            .searchable(text: $viewModel.query.search, prompt: "Akışta ara")
            .onSubmit(of: .search) { Task { await viewModel.reload() } }
            .refreshable { await viewModel.reload() }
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

private struct FeedRow: View {
    let item: FeedItem

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Label(item.type.label, systemImage: item.type.systemImage)
                        .labelStyle(.titleAndIcon)
                    if let category = item.categoryLabel {
                        Text("·")
                        Text(category)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                Text(item.title)
                    .font(.headline)
                    .lineLimit(3)

                if let summary = item.summary, !summary.isEmpty {
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Text(metaLine)
                    .font(.caption)
                    .foregroundStyle(item.type == .event ? Color.accentColor : .secondary)
            }

            Spacer(minLength: 0)

            if let imageUrl = item.imageUrl {
                RemoteImage(url: imageUrl) { image in
                    image.aspectRatio(contentMode: .fill)
                } placeholder: {
                    Color(.secondarySystemBackground)
                }
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    private var metaLine: String {
        if item.type == .event, let start = item.eventStartAt {
            let date = start.formatted(.dateTime.day().month(.wide).hour().minute().locale(Locale(identifier: "tr_TR")))
            let place = item.online == true ? "Online" : (item.eventCity ?? "")
            return [date, place].filter { !$0.isEmpty }.joined(separator: " · ")
        }
        let relative = item.publishedAt.formatted(.relative(presentation: .named).locale(Locale(identifier: "tr_TR")))
        return [item.sourceName, relative].compactMap { $0 }.joined(separator: " · ")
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
