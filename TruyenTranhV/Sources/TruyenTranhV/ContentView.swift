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
                Picker("Danh mục", selection: $selectedFeed) {
                    ForEach(TruyenQQAPI.FeedType.allCases) { type in
                        Text(type.title).tag(type)
                    }
                }
                .pickerStyle(.segmented)
                .padding()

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
                            }
                        }
                        .padding(.horizontal)

                        Button {
                            Task { await loadMore() }
                        } label: {
                            if isLoadingMore {
                                ProgressView()
                                    .padding()
                            } else {
                                Text("Tải thêm truyện (Trang \(currentPage + 1))")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(.blue.opacity(0.12))
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .padding()
                            }
                        }
                        .disabled(isLoadingMore)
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
            .onSubmit(of: .search) {
                Task { await performSearch() }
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
    @AppStorage("bookmarked_qq") private var bookmarkedData: Data = Data()

    private var bookmarks: [QQComic] {
        (try? JSONDecoder().decode([QQComic].self, from: bookmarkedData)) ?? []
    }

    private let columns = [
        GridItem(.adaptive(minimum: 110), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            Group {
                if bookmarks.isEmpty {
                    ContentUnavailableView("Thư viện trống", systemImage: "bookmark", description: Text("Lưu truyện yêu thích để đọc lại nhanh"))
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(bookmarks) { comic in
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
