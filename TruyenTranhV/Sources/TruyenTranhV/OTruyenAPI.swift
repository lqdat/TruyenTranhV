import Foundation

actor TruyenQQAPI {
    static let shared = TruyenQQAPI()
    private let baseURL = "https://truyenqq.com.vn"

    enum FeedType: String, CaseIterable, Identifiable {
        case home = ""
        case hot = "/truyen-hot/"

        var id: String { rawValue }
        var title: String {
            switch self {
            case .home: return "Mới cập nhật"
            case .hot: return "Truyện Hot"
            }
        }
    }

    func fetchList(feed: FeedType, page: Int = 1) async throws -> [QQComic] {
        let sep = feed.rawValue.isEmpty ? "" : ""
        let urlString = page <= 1 ? "\(baseURL)\(feed.rawValue)" : "\(baseURL)\(feed.rawValue)?page=\(page)"
        let html = try await fetchHTML(urlString)
        return parseComicCards(from: html)
    }

    func search(keyword: String) async throws -> [QQComic] {
        let encoded = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? keyword
        let html = try await fetchHTML("\(baseURL)/search?q=\(encoded)")
        return parseComicCards(from: html)
    }

    func fetchChapters(slug: String) async throws -> [QQChapter] {
        let html = try await fetchHTML("\(baseURL)/\(slug)")
        let escapedSlug = NSRegularExpression.escapedPattern(for: slug)
        let pattern = #"href="(/\#(escapedSlug)/chapter-[^"]+)"[^>]*>([^<]+)<"#
        let regex = try NSRegularExpression(pattern: pattern.replacingOccurrences(of: #"\/\#\(escapedSlug\)"#, with: "/\(escapedSlug)"), options: [.caseInsensitive])
        let ns = html as NSString
        let matches = regex.matches(in: html, range: NSRange(location: 0, length: ns.length))
        var seen = Set<String>()
        var result: [QQChapter] = []
        for m in matches {
            let path = ns.substring(with: m.range(at: 1))
            let title = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
            if seen.insert(path).inserted {
                result.append(QQChapter(id: path, title: title))
            }
        }
        return result
    }

    func fetchChapterImages(chapterPath: String) async throws -> [URL] {
        let urlString = chapterPath.hasPrefix("http") ? chapterPath : "\(baseURL)\(chapterPath)"
        let html = try await fetchHTML(urlString)
        let pattern = #"<img[^>]+(?:data-original|data-src|src)="(/media/images/[^"]+)"#
        let regex = try NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
        let ns = html as NSString
        let matches = regex.matches(in: html, range: NSRange(location: 0, length: ns.length))
        var urls: [URL] = []
        for m in matches {
            let path = ns.substring(with: m.range(at: 1))
            if let url = URL(string: "\(baseURL)\(path)") {
                urls.append(url)
            }
        }
        return urls
    }

    private func parseComicCards(from html: String) -> [QQComic] {
        let pattern = #"<a[^>]+href="/([a-z0-9-]+)"[^>]*>\s*<img[^>]+(?:data-original|data-src|src)="(/media/book/[^"]+)"[^>]*alt="([^"]*)""#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
            return []
        }
        let ns = html as NSString
        let matches = regex.matches(in: html, range: NSRange(location: 0, length: ns.length))
        var seen = Set<String>()
        var comics: [QQComic] = []
        for m in matches {
            let slug = ns.substring(with: m.range(at: 1))
            let cover = ns.substring(with: m.range(at: 2))
            let rawTitle = ns.substring(with: m.range(at: 3)).trimmingCharacters(in: .whitespacesAndNewlines)
            let title = rawTitle.isEmpty ? slug.replacingOccurrences(of: "-", with: " ").capitalized : rawTitle
            if seen.insert(slug).inserted {
                comics.append(QQComic(id: slug, title: title, coverPath: cover))
            }
        }
        return comics
    }

    private func fetchHTML(_ urlString: String) async throws -> String {
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 20
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        req.setValue("\(baseURL)/", forHTTPHeaderField: "Referer")
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return String(decoding: data, as: UTF8.self)
    }
}
