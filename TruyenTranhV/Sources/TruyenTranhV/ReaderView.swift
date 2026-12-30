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
    @State private var eyeProtect = true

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
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Color.white.opacity(0.06))
                                        .frame(height: 360)
                                        .overlay {
                                            ProgressView()
                                                .tint(.white.opacity(0.7))
                                        }
                                @unknown default:
                                    EmptyView()
                                }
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
