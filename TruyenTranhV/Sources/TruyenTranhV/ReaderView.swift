import SwiftUI

final class ComicImageLoader: @unchecked Sendable {
    static let shared = ComicImageLoader()
    private let cache = NSCache<NSURL, UIImage>()
    private let session: URLSession

    private init() {
        cache.countLimit = 120
        let config = URLSessionConfiguration.default
        config.httpMaximumConnectionsPerHost = 12
        config.requestCachePolicy = .useProtocolCachePolicy
        config.urlCache = URLCache(memoryCapacity: 48 * 1024 * 1024, diskCapacity: 256 * 1024 * 1024)
        session = URLSession(configuration: config)
    }

    func load(url: URL) async -> UIImage? {
        if let cached = cache.object(forKey: url as NSURL) {
            return cached
        }
        for attempt in 0..<2 {
            var req = URLRequest(url: url)
            req.timeoutInterval = 15
            req.setValue("https://nettruyenus.monster/", forHTTPHeaderField: "Referer")
            req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
            if let (data, response) = try? await session.data(for: req),
               let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
               let img = await Task.detached(priority: .userInitiated, operation: { UIImage(data: data) }).value {
                cache.setObject(img, forKey: url as NSURL)
                return img
            }
            if attempt == 0 {
                try? await Task.sleep(for: .milliseconds(300))
            }
        }
        return nil
    }

    func prefetch(urls: [URL]) {
        for url in urls.prefix(10) {
            if cache.object(forKey: url as NSURL) == nil {
                Task.detached(priority: .utility) {
                    _ = await self.load(url: url)
                }
            }
        }
    }
}

struct CachedComicImage: View {
    let url: URL
    let pageNumber: Int
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
            } else if failed {
                Text("Lỗi tải trang \(pageNumber)")
                    .foregroundStyle(.gray)
                    .frame(height: 220)
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.06))
                    .frame(height: 360)
                    .overlay {
                        ProgressView()
                            .tint(.white.opacity(0.7))
                    }
            }
        }
        .task(id: url) {
            failed = false
            if let loaded = await ComicImageLoader.shared.load(url: url) {
                image = loaded
            } else {
                failed = true
            }
        }
    }
}

struct ReaderView: View {
    let chapters: [QQChapter]
    let initialIndex: Int
    let comicID: String
    let comicTitle: String

    @State private var currentIndex: Int
    @State private var pageURLs: [URL] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showHUD = true
    @State private var eyeProtect = true

    init(chapters: [QQChapter], initialIndex: Int, comicID: String, comicTitle: String) {
        self.chapters = chapters
        self.initialIndex = initialIndex
        self.comicID = comicID
        self.comicTitle = comicTitle
        _currentIndex = State(initialValue: initialIndex)
    }

    private var currentChapter: QQChapter {
        chapters[currentIndex]
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if isLoading {
                ProgressView("Đang tải chương...")
                    .tint(.white)
                    .foregroundStyle(.white)
            } else if let errorMessage {
                VStack(spacing: 12) {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                    Button("Thử lại") {
                        Task { await loadChapter() }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding()
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(pageURLs.enumerated()), id: \.offset) { idx, url in
                            CachedComicImage(url: url, pageNumber: idx + 1)
                                .onAppear {
                                    let upcoming = Array(pageURLs.dropFirst(idx + 1).prefix(10))
                                    ComicImageLoader.shared.prefetch(urls: upcoming)
                                }
                        }
                    }
                }
                .overlay {
                    if eyeProtect {
                        Color.black.opacity(0.22)
                            .allowsHitTesting(false)
                            .ignoresSafeArea()
                    }
                }
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showHUD.toggle()
                    }
                }
            }

            if showHUD {
                VStack {
                    Spacer()
                    HStack(spacing: 16) {
                        Button {
                            if currentIndex + 1 < chapters.count {
                                currentIndex += 1
                            }
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.subheadline.weight(.semibold))
                        }
                        .disabled(currentIndex + 1 >= chapters.count)

                        Text(currentChapter.title)
                            .font(.caption2)
                            .lineLimit(1)

                        Button {
                            eyeProtect.toggle()
                        } label: {
                            Image(systemName: eyeProtect ? "eye.fill" : "eye")
                                .font(.caption)
                                .foregroundStyle(eyeProtect ? .yellow : .primary)
                        }

                        Button {
                            if currentIndex - 1 >= 0 {
                                currentIndex -= 1
                            }
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.subheadline.weight(.semibold))
                        }
                        .disabled(currentIndex - 1 < 0)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .padding(.bottom, 8)
                }
            }
        }
        .navigationTitle(currentChapter.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(showHUD ? .visible : .hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task(id: currentIndex) {
            await loadChapter()
        }
    }

    private func loadChapter() async {
        LibraryStore.shared.setLastRead(comicID: comicID, chapterID: currentChapter.id)
        isLoading = true
        errorMessage = nil
        do {
            pageURLs = try await TruyenQQAPI.shared.fetchChapterImages(chapterPath: currentChapter.id)
        } catch {
            errorMessage = "Không tải được chương: \(error.localizedDescription)"
        }
        isLoading = false
    }
}
