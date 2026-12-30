import Foundation

actor TruyenQQAPI {
    static let shared = TruyenQQAPI()
    private let baseURL = "https://nettruyenus.monster"
    private var listCache: [String: [QQComic]] = [:]
    private var chaptersCache: [String: [QQChapter]] = [:]
    private var imagesCache: [String: [URL]] = [:]

    enum FeedType: String, CaseIterable, Identifiable {
        case home = ""
        case action = "/the-loai/action"
        case manhwa = "/the-loai/manhwa"
        case manhua = "/the-loai/manhua"
        case manga = "/the-loai/manga"
        case fantasy = "/the-loai/fantasy"
        case romance = "/the-loai/romance"
        case comedy = "/the-loai/comedy"
        case adventure = "/the-loai/adventure"
        case shounen = "/the-loai/shounen"

        var id: String { rawValue }
        var title: String {
            switch self {
            case .home: return "Mới cập nhật"
            case .action: return "Action"
            case .manhwa: return "Manhwa"
            case .manhua: return "Manhua"
            case .manga: return "Manga"
            case .fantasy: return "Fantasy"
            case .romance: return "Romance"
            case .comedy: return "Comedy"
            case .adventure: return "Adventure"
            case .shounen: return "Shounen"
            }
        }
    }

    func fetchList(feed: FeedType, page: Int = 1) async throws -> [QQComic] {
        let urlString: String
        if page <= 1 {
            urlString = "\(baseURL)\(feed.rawValue)"
        } else if feed.rawValue.contains("?") {
            urlString = "\(baseURL)\(feed.rawValue)&page=\(page)"
        } else {
            urlString = "\(baseURL)\(feed.rawValue)?page=\(page)"
        }
        let key = "\(feed.rawValue)#\(page)"
        if let cached = listCache[key] { return cached }
        let html = try await fetchHTML(urlString)
        let parsed = parseComicCards(from: html)
        if !parsed.isEmpty { listCache[key] = parsed }
        return parsed
    }

    func search(keyword: String) async throws -> [QQComic] {
        let encoded = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? keyword
        let html = try await fetchHTML("\(baseURL)/tim-kiem?q=\(encoded)")
        return parseComicCards(from: html)
    }

    func fetchChapters(slug: String) async throws -> [QQChapter] {
        if let cached = chaptersCache[slug] { return cached }
        let html = try await fetchHTML("\(baseURL)/\(slug)")
        let escapedSlug = NSRegularExpression.escapedPattern(for: slug)
        let pattern = #"href="(https://nettruyenus\.monster/"# + escapedSlug + #"/[^"]+)"[^>]*>([^<]+)<"#
        let regex = try NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
        let ns = html as NSString
        let matches = regex.matches(in: html, range: NSRange(location: 0, length: ns.length))
        var seen = Set<String>()
        var result: [QQChapter] = []
        for m in matches {
            let url = ns.substring(with: m.range(at: 1))
            let title = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
            if title.isEmpty || title.contains("Đọc từ đầu") || title.contains("Đọc mới nhất") {
                continue
            }
            if seen.insert(url).inserted {
                result.append(QQChapter(id: url, title: title))
            }
        }
        if !result.isEmpty { chaptersCache[slug] = result }
        return result
    }

    func fetchChapterImages(chapterPath: String) async throws -> [URL] {
        if let cached = imagesCache[chapterPath] { return cached }
        let html = try await fetchHTML(chapterPath)
        let pattern = #"<img[^>]+(?:data-original|data-src|src)="(https://api\.khotruyen\.site/[^"]+)""#
        let regex = try NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
        let ns = html as NSString
        let matches = regex.matches(in: html, range: NSRange(location: 0, length: ns.length))
        var urls: [URL] = []
        for m in matches {
            let raw = ns.substring(with: m.range(at: 1)).replacingOccurrences(of: "&amp;", with: "&")
            if let url = URL(string: raw) {
                urls.append(url)
            }
        }
        if !urls.isEmpty { imagesCache[chapterPath] = urls }
        return urls
    }

    private func parseComicCards(from html: String) -> [QQComic] {
        let pattern = #"<a[^>]+href="https://nettruyenus\.monster/([a-z0-9-]+)"[^>]*>\s*<img[^>]+(?:data-original|data-src|src)="(https://api\.khotruyen\.site/[^"]+)"[^>]*alt="([^"]*)""#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
            return []
        }
        let ns = html as NSString
        let matches = regex.matches(in: html, range: NSRange(location: 0, length: ns.length))
        var seen = Set<String>()
        var comics: [QQComic] = []
        for m in matches {
            let slug = ns.substring(with: m.range(at: 1))
            let cover = ns.substring(with: m.range(at: 2)).replacingOccurrences(of: "&amp;", with: "&")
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
