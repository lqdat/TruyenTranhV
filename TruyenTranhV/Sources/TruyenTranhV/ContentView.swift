import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            ExploreView()
                .tabItem {
                    Label("Khám phá", systemImage: "books.vertical")
                }

            SearchView()
                .tabItem {
                    Label("Tìm kiếm", systemImage: "magnifyingglass")
                }

            LibraryView()
                .tabItem {
                    Label("Thư viện", systemImage: "bookmark")
                }
        }
    }
}

struct ExploreView: View {
    @State private var selectedFeed: TruyenQQAPI.FeedType = .home
    @State private var comics: [QQComic] = []
    @State private var currentPage = 1
    @State private var isLoading = false
    @State private var isLoadingMore = false
    @State private var errorMessage: String?

    private let columns = [
        GridItem(.adaptive(minimum: 110), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(TruyenQQAPI.FeedType.allCases) { type in
                            Button {
                                selectedFeed = type
                            } label: {
                                Text(type.title)
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(selectedFeed == type ? Color.accentColor : Color.gray.opacity(0.15))
                                    .foregroundStyle(selectedFeed == type ? .white : .primary)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 10)
                }

                if isLoading && comics.isEmpty {
                    Spacer()
                    ProgressView("Đang tải truyện...")
                    Spacer()
                } else if let errorMessage, comics.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                        Button("Thử lại") {
                            Task { await load() }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding()
                    Spacer()
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(comics) { comic in
                                NavigationLink {
                                    ComicDetailView(comic: comic)
                                } label: {
                                    ComicCardView(comic: comic)
                                }
                                .buttonStyle(.plain)
                                .onAppear {
                                    if comic.id == comics.last?.id {
                                        Task { await loadMore() }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal)

                        if isLoadingMore {
                            ProgressView("Đang tải thêm...")
                                .padding()
                        }
                    }
                    .refreshable {
                        await load()
                    }
                }
            }
            .navigationTitle("NétTruyện")
            .task(id: selectedFeed) {
                await load()
            }
        }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        currentPage = 1
        do {
            comics = try await TruyenQQAPI.shared.fetchList(feed: selectedFeed, page: 1)
        } catch {
            errorMessage = "Lỗi tải dữ liệu: \(error.localizedDescription)"
        }
        isLoading = false
    }

    private func loadMore() async {
        guard !isLoadingMore else { return }
        isLoadingMore = true
        let nextPage = currentPage + 1
        if let more = try? await TruyenQQAPI.shared.fetchList(feed: selectedFeed, page: nextPage), !more.isEmpty {
            let existing = Set(comics.map(\.id))
            comics.append(contentsOf: more.filter { !existing.contains($0.id) })
            currentPage = nextPage
        }
        isLoadingMore = false
    }
}

struct SearchView: View {
    @State private var query = ""
    @State private var results: [QQComic] = []
    @State private var isSearching = false

    private let columns = [
        GridItem(.adaptive(minimum: 110), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            Group {
                if isSearching {
                    ProgressView("Đang tìm...")
                } else if results.isEmpty {
                    ContentUnavailableView("Tìm truyện tranh", systemImage: "magnifyingglass", description: Text("Nhập tên truyện để tìm kiếm"))
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(results) { comic in
                                NavigationLink {
                                    ComicDetailView(comic: comic)
                                } label: {
                                    ComicCardView(comic: comic)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("Tìm kiếm")
            .searchable(text: $query, prompt: "Tên truyện...")
            .task(id: query) {
                let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else {
                    results = []
                    return
                }
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled else { return }
                await performSearch()
            }
        }
    }

    private func performSearch() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isSearching = true
        do {
            results = try await TruyenQQAPI.shared.search(keyword: trimmed)
        } catch {
            results = []
        }
        isSearching = false
    }
}

struct LibraryView: View {
    private var store = LibraryStore.shared
    @State private var backupMessage: String?

    private let columns = [
        GridItem(.adaptive(minimum: 110), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            Group {
                if store.bookmarks.isEmpty {
                    ContentUnavailableView("Thư viện trống", systemImage: "bookmark", description: Text("Lưu truyện yêu thích để đọc lại nhanh"))
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(store.bookmarks) { comic in
                                NavigationLink {
                                    ComicDetailView(comic: comic)
                                } label: {
                                    ComicCardView(comic: comic)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("Thư viện")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Sao lưu") {
                        if let json = store.exportBackupJSON() {
                            UIPasteboard.general.string = json
                            backupMessage = "Đã copy dữ liệu sao lưu vào clipboard."
                        }
                    }
                    Button("Khôi phục") {
                        if let text = UIPasteboard.general.string, store.importBackupJSON(text) {
                            backupMessage = "Đã khôi phục thư viện và lịch sử đọc."
                        } else {
                            backupMessage = "Clipboard không có dữ liệu sao lưu hợp lệ."
                        }
                    }
                }
            }
            .alert("Thư viện", isPresented: Binding(get: { backupMessage != nil }, set: { if !$0 { backupMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(backupMessage ?? "")
            }
        }
    }
}

struct ComicCardView: View {
    let comic: QQComic

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            AsyncImage(url: comic.coverURL) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                default:
                    Rectangle().fill(.gray.opacity(0.2))
                }
            }
            .frame(height: 155)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Text(comic.title)
                .font(.caption)
                .fontWeight(.medium)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
    }
}
