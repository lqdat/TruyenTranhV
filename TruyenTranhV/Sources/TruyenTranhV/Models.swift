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
