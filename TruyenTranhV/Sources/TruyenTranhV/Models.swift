import Foundation

struct QQComic: Identifiable, Codable, Hashable, Sendable {
    let id: String      // slug, e.g. "vo-luyen-dinh-phong"
    let title: String
    let coverPath: String

    var coverURL: URL? {
        if coverPath.hasPrefix("http") {
            return URL(string: coverPath)
        }
        return URL(string: "https://truyenqq.com.vn\(coverPath)")
    }
}

struct QQChapter: Identifiable, Hashable, Sendable {
    let id: String      // path, e.g. "/vo-luyen-dinh-phong/chapter-3860"
    let title: String
}

@MainActor
@Observable
final class LibraryStore {
    static let shared = LibraryStore()
    private(set) var bookmarks: [QQComic] = []
    private(set) var history: [String: String] = [:] // comicID -> chapterID
    private let fileURL: URL
    private let historyURL: URL

    private init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fileURL = docs.appendingPathComponent("bookmarks.json")
        historyURL = docs.appendingPathComponent("history.json")
        load()
    }

    func lastReadChapter(for comicID: String) -> String? {
        history[comicID]
    }

    func setLastRead(comicID: String, chapterID: String) {
        history[comicID] = chapterID
        if let data = try? JSONEncoder().encode(history) {
            try? data.write(to: historyURL, options: .atomic)
        }
    }

    func isBookmarked(_ comic: QQComic) -> Bool {
        bookmarks.contains { $0.id == comic.id }
    }

    func toggle(_ comic: QQComic) {
        if let idx = bookmarks.firstIndex(where: { $0.id == comic.id }) {
            bookmarks.remove(at: idx)
        } else {
            bookmarks.insert(comic, at: 0)
        }
        save()
    }

    private func load() {
        if let data = try? Data(contentsOf: fileURL),
           let list = try? JSONDecoder().decode([QQComic].self, from: data) {
            bookmarks = list
        }
        if let hData = try? Data(contentsOf: historyURL),
           let dict = try? JSONDecoder().decode([String: String].self, from: hData) {
            history = dict
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(bookmarks) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
