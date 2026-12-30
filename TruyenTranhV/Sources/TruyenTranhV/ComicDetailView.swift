import SwiftUI

struct ComicDetailView: View {
    let comic: QQComic

    @State private var chapters: [QQChapter] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    private var store = LibraryStore.shared

    private var isBookmarked: Bool {
        store.isBookmarked(comic)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 14) {
                    AsyncImage(url: comic.coverURL) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFill()
                        default:
                            Rectangle().fill(.gray.opacity(0.2))
                        }
                    }
                    .frame(width: 110, height: 155)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                    VStack(alignment: .leading, spacing: 8) {
                        Text(comic.title)
                            .font(.headline)
                        Text("Nguồn: NetTruyen")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button {
                            toggleBookmark()
                        } label: {
                            Label(isBookmarked ? "Đã lưu vào thư viện" : "Thêm vào thư viện", systemImage: isBookmarked ? "bookmark.fill" : "bookmark")
                                .font(.caption.weight(.medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(isBookmarked ? Color.accentColor : Color.gray.opacity(0.18))
                                .foregroundStyle(isBookmarked ? .white : .primary)
                                .clipShape(Capsule())
                        }
                    }
                }

                if isLoading {
                    ProgressView("Đang tải danh sách chương...")
                        .frame(maxWidth: .infinity, minHeight: 120)
                } else if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                        .font(.subheadline)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        if let lastID = store.lastReadChapter(for: comic.id),
                           let lastIdx = chapters.firstIndex(where: { $0.id == lastID }) {
                            NavigationLink {
                                ReaderView(
                                    chapters: chapters,
                                    initialIndex: lastIdx,
                                    comicID: comic.id,
                                    comicTitle: comic.title
                                )
                            } label: {
                                Label("Đọc tiếp: \(chapters[lastIdx].title)", systemImage: "play.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(Color.accentColor)
                                    .foregroundStyle(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }

                        Text("Danh sách chương (\(chapters.count))")
                            .font(.headline)

                        LazyVStack(spacing: 8) {
                            ForEach(Array(chapters.enumerated()), id: \.element.id) { index, chapter in
                                let isLastRead = store.lastReadChapter(for: comic.id) == chapter.id
                                NavigationLink {
                                    ReaderView(
                                        chapters: chapters,
                                        initialIndex: index,
                                        comicID: comic.id,
                                        comicTitle: comic.title
                                    )
                                } label: {
                                    HStack {
                                        Text(chapter.title)
                                            .font(.subheadline)
                                            .foregroundStyle(isLastRead ? Color.accentColor : .primary)
                                            .fontWeight(isLastRead ? .semibold : .regular)
                                            .lineLimit(1)
                                        Spacer()
                                        if isLastRead {
                                            Text("Đang đọc")
                                                .font(.caption2)
                                                .foregroundStyle(Color.accentColor)
                                        }
                                        Image(systemName: "chevron.right")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.vertical, 10)
                                    .padding(.horizontal, 12)
                                    .background(isLastRead ? Color.accentColor.opacity(0.12) : .gray.opacity(0.1))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle(comic.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    toggleBookmark()
                } label: {
                    Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                }
            }
        }
        .task {
            await loadChapters()
        }
    }

    private func loadChapters() async {
        isLoading = true
        errorMessage = nil
        do {
            chapters = try await TruyenQQAPI.shared.fetchChapters(slug: comic.id)
        } catch {
            errorMessage = "Không tải được chương: \(error.localizedDescription)"
        }
        isLoading = false
    }

    private func toggleBookmark() {
        store.toggle(comic)
    }
}
