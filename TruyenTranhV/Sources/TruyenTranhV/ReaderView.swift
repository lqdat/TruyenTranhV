import SwiftUI

struct ReaderView: View {
    let chapters: [QQChapter]
    let initialIndex: Int
    let comicTitle: String

    @State private var currentIndex: Int
    @State private var pageURLs: [URL] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showHUD = true

    init(chapters: [QQChapter], initialIndex: Int, comicTitle: String) {
        self.chapters = chapters
        self.initialIndex = initialIndex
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
                            AsyncImage(url: url) { phase in
                                switch phase {
                                case .success(let image):
                                    image
                                        .resizable()
                                        .scaledToFit()
                                        .frame(maxWidth: .infinity)
                                case .failure:
                                    Text("Lỗi tải trang \(idx + 1)")
                                        .foregroundStyle(.gray)
                                        .frame(height: 220)
                                case .empty:
                                    ProgressView()
                                        .tint(.white)
                                        .frame(height: 320)
                                @unknown default:
                                    EmptyView()
                                }
                            }
                        }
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
                    HStack(spacing: 20) {
                        Button {
                            if currentIndex + 1 < chapters.count {
                                currentIndex += 1
                            }
                        } label: {
                            Label("Trước", systemImage: "chevron.left")
                        }
                        .disabled(currentIndex + 1 >= chapters.count)

                        Spacer()

                        Text(currentChapter.title)
                            .font(.caption)
                            .lineLimit(1)

                        Spacer()

                        Button {
                            if currentIndex - 1 >= 0 {
                                currentIndex -= 1
                            }
                        } label: {
                            Label("Sau", systemImage: "chevron.right")
                        }
                        .disabled(currentIndex - 1 < 0)
                    }
                    .padding()
                    .background(.ultraThinMaterial)
                }
            }
        }
        .navigationTitle(currentChapter.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(showHUD ? .visible : .hidden, for: .navigationBar)
        .task(id: currentIndex) {
            await loadChapter()
        }
    }

    private func loadChapter() async {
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
