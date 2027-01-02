#!/usr/bin/env swift
// Build-time helper: fetches verified PD/CC landmark photos from Wikipedia/Wikimedia Commons,
// strips metadata, resizes to max 800 px JPEG (q=0.68), and writes .tmp-assets/landmark_credits.json.
// Usage:
//   swift scripts/fetch-landmark-photos.swift
//   swift scripts/fetch-landmark-photos.swift --force
//   swift scripts/fetch-landmark-photos.swift --only giza,mount-everest

import Foundation
import CryptoKit
import ImageIO
import CoreGraphics
import UniformTypeIdentifiers

struct LandmarkSource {
    let id: String
    let wikiTitle: String
    let preferredFile: String?

    init(_ id: String, _ wikiTitle: String, file: String? = nil) {
        self.id = id
        self.wikiTitle = wikiTitle
        self.preferredFile = file
    }
}

struct CreditEntry: Codable {
    let id: String
    let file: String
    let width: Int
    let height: Int
    let bytes: Int
    let aspect: Double
    let credit: String
    let license: String
    let sourceURL: String
}

let sources: [LandmarkSource] = [
    // 7 Ancient Wonders
    LandmarkSource("giza", "Great Pyramid of Giza"),
    LandmarkSource("babylon", "Hanging Gardens of Babylon"),
    LandmarkSource("artemis", "Temple of Artemis", file: "Templo-Artemisa-Efeso-2017.jpg"),
    LandmarkSource("zeus", "Statue of Zeus at Olympia"),
    LandmarkSource("mausoleum", "Mausoleum at Halicarnassus"),
    LandmarkSource("colossus", "Colossus of Rhodes"),
    LandmarkSource("lighthouse", "Lighthouse of Alexandria"),

    // New 7 Wonders
    LandmarkSource("great-wall", "Great Wall of China"),
    LandmarkSource("petra", "Petra"),
    LandmarkSource("christ", "Christ the Redeemer (statue)", file: "Christ the Redeemer 3.jpg"),
    LandmarkSource("machu-picchu", "Machu Picchu"),
    LandmarkSource("chichen-itza", "Chichen Itza"),
    LandmarkSource("colosseum", "Colosseum"),
    LandmarkSource("taj-mahal", "Taj Mahal"),

    // Existing 15 Natural Wonders
    LandmarkSource("mount-everest", "Mount Everest"),
    LandmarkSource("grand-canyon", "Grand Canyon"),
    LandmarkSource("great-barrier-reef", "Great Barrier Reef"),
    LandmarkSource("victoria-falls", "Victoria Falls", file: "Victoria Falls - VicFalls3464.jpg"),
    LandmarkSource("mount-kilimanjaro", "Mount Kilimanjaro"),
    LandmarkSource("table-mountain", "Table Mountain"),
    LandmarkSource("iguazu-falls", "Iguazu Falls"),
    LandmarkSource("salar-de-uyuni", "Salar de Uyuni"),
    LandmarkSource("mount-fuji", "Mount Fuji"),
    LandmarkSource("ha-long-bay", "Hạ Long Bay"),
    LandmarkSource("uluru", "Uluru"),
    LandmarkSource("mariana-trench", "Mariana Trench"),
    LandmarkSource("galapagos", "Galápagos Islands"),
    LandmarkSource("vatnajokull", "Vatnajökull"),
    LandmarkSource("mount-erebus", "Mount Erebus"),

    // New 9 Natural Wonders
    LandmarkSource("angel-falls", "Angel Falls", file: "Lacascadamasbelladelmunto.jpg"),
    LandmarkSource("perito-moreno", "Perito Moreno Glacier"),
    LandmarkSource("banff-moraine-lake", "Moraine Lake"),
    LandmarkSource("yellowstone-prismatic", "Grand Prismatic Spring"),
    LandmarkSource("giants-causeway", "Giant's Causeway"),
    LandmarkSource("pamukkale", "Pamukkale"),
    LandmarkSource("richat-structure", "Richat Structure"),
    LandmarkSource("zhangjiajie", "Zhangjiajie National Forest Park"),
    LandmarkSource("milford-sound", "Milford Sound"),

    // Existing 9 Major Landmarks (Burj Khalifa & Sydney Opera House moved to Iconic Buildings)
    LandmarkSource("eiffel-tower", "Eiffel Tower"),
    LandmarkSource("statue-of-liberty", "Statue of Liberty"),
    LandmarkSource("golden-gate-bridge", "Golden Gate Bridge"),
    LandmarkSource("stonehenge", "Stonehenge"),
    LandmarkSource("st-basils", "Saint Basil's Cathedral"),
    LandmarkSource("angkor-wat", "Angkor Wat"),
    LandmarkSource("borobudur", "Borobudur"),
    LandmarkSource("easter-island-moai", "Moai"),
    LandmarkSource("panama-canal", "Panama Canal", file: "Panama Canal Miraflores Locks.jpg"),

    // New 9 Major Landmarks
    LandmarkSource("acropolis-athens", "Acropolis of Athens"),
    LandmarkSource("hagia-sophia", "Hagia Sophia"),
    LandmarkSource("alhambra", "Alhambra"),
    LandmarkSource("mont-saint-michel", "Mont-Saint-Michel"),
    LandmarkSource("forbidden-city", "Forbidden City"),
    LandmarkSource("great-mosque-djenne", "Great Mosque of Djenné"),
    LandmarkSource("lalibela", "Church of Saint George, Lalibela"),
    LandmarkSource("great-zimbabwe", "Great Zimbabwe"),
    LandmarkSource("teotihuacan", "Teotihuacan"),

    // 12 Iconic Buildings (2 moved + 10 new)
    LandmarkSource("sydney-opera-house", "Sydney Opera House"),
    LandmarkSource("burj-khalifa", "Burj Khalifa"),
    LandmarkSource("empire-state-building", "Empire State Building", file: "View of Empire State Building from Rockefeller Center New York City dllu.jpg"),
    LandmarkSource("fallingwater", "Fallingwater"),
    LandmarkSource("palace-of-westminster", "Palace of Westminster"),
    LandmarkSource("sagrada-familia", "Sagrada Família", file: "Sagrada Familia, Barcelona (P1170702-RR).jpg"),
    LandmarkSource("florence-duomo", "Florence Cathedral"),
    LandmarkSource("neuschwanstein", "Neuschwanstein Castle"),
    LandmarkSource("petronas-towers", "Petronas Towers", file: "Petronas Panorama II (4to3).jpg"),
    LandmarkSource("marina-bay-sands", "Marina Bay Sands"),
    LandmarkSource("taipei-101", "Taipei 101", file: "Taipei 101 from Xiangshan 20260927 (cropped).jpg"),
    LandmarkSource("shanghai-tower", "Shanghai Tower", file: "Lujiazui skyline across the Huangpu River at night Shanghai dllu.jpg"),

    // 11 Planetary Landmarks (NASA / public domain imagery)
    LandmarkSource("olympus-mons", "Olympus Mons"),
    LandmarkSource("valles-marineris", "Valles Marineris"),
    LandmarkSource("jezero-crater", "Jezero (crater)"),
    LandmarkSource("gale-crater", "Gale (crater)", file: "Curiosity - Robot Geologist and Chemist in One!.jpg"),
    LandmarkSource("arcadia-planitia", "Arcadia Planitia"),
    LandmarkSource("apollo-11", "Apollo 11"),
    LandmarkSource("apollo-17", "Apollo 17"),
    LandmarkSource("shackleton", "Shackleton (crater)", file: "LRO Shackleton Center.jpg"),
    LandmarkSource("caloris-basin", "Caloris Planitia"),
    LandmarkSource("great-red-spot", "Great Red Spot"),
    LandmarkSource("tombaugh-regio", "Tombaugh Regio", file: "Pluto in True Color - High-Res.jpg")
]

let args = Array(CommandLine.arguments.dropFirst())
let force = args.contains("--force")
var onlyIDs: Set<String>? = nil
if let idx = args.firstIndex(of: "--only") {
    guard idx + 1 < args.count, !args[idx + 1].hasPrefix("-") else {
        fputs("Error: --only requires a comma-separated list of landmark IDs\n", stderr)
        exit(2)
    }
    onlyIDs = Set(args[idx + 1].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
}

let fm = FileManager.default
let rootDir = URL(fileURLWithPath: fm.currentDirectoryPath)
let outDir = rootDir.appendingPathComponent("Sources/AtlasCore/Resources/landmarks", isDirectory: true)
let tmpDir = rootDir.appendingPathComponent(".tmp-assets", isDirectory: true)
let creditsFile = tmpDir.appendingPathComponent("landmark_credits.json")
try fm.createDirectory(at: outDir, withIntermediateDirectories: true)
try fm.createDirectory(at: tmpDir, withIntermediateDirectories: true)

let userAgent = "PlanetEarthAtlas/1.0.2 (https://github.com/NewGuy012/planet-earth; macOS atlas build script)"
let maxEdge = 800
let jpegQuality: CGFloat = 0.68
let maxDownloadBytes = 12 * 1024 * 1024

let allowedHosts: Set<String> = [
    "en.wikipedia.org",
    "commons.wikimedia.org",
    "upload.wikimedia.org"
]

func isAllowedURL(_ url: URL) -> Bool {
    guard url.scheme?.lowercased() == "https",
          url.user == nil, url.password == nil,
          let host = url.host?.lowercased(),
          allowedHosts.contains(host) else { return false }
    return url.port == nil || url.port == 443
}

final class BoundedFetchDelegate: NSObject, URLSessionDataDelegate {
    private let lock = NSLock()
    private var states: [Int: (data: Data, response: URLResponse?, error: Error?, sem: DispatchSemaphore)] = [:]

    func register(taskID: Int, sem: DispatchSemaphore) {
        lock.lock()
        states[taskID] = (Data(), nil, nil, sem)
        lock.unlock()
    }

    func finish(taskID: Int) -> (data: Data?, response: URLResponse?, error: Error?) {
        lock.lock()
        defer { lock.unlock() }
        guard let st = states.removeValue(forKey: taskID) else { return (nil, nil, nil) }
        return (st.data, st.response, st.error)
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        if let url = request.url, isAllowedURL(url) {
            completionHandler(request)
        } else {
            task.cancel()
            completionHandler(nil)
        }
    }

    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        lock.lock()
        if var st = states[dataTask.taskIdentifier] {
            st.response = response
            if let http = response as? HTTPURLResponse, http.expectedContentLength > Int64(maxDownloadBytes) {
                st.error = NSError(domain: "Fetcher", code: 2, userInfo: [NSLocalizedDescriptionKey: "Oversized Content-Length (\(http.expectedContentLength))"])
                states[dataTask.taskIdentifier] = st
                lock.unlock()
                completionHandler(.cancel)
                return
            }
            states[dataTask.taskIdentifier] = st
        }
        lock.unlock()
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.lock()
        guard var st = states[dataTask.taskIdentifier] else {
            lock.unlock()
            return
        }
        if st.data.count + data.count > maxDownloadBytes {
            st.error = NSError(domain: "Fetcher", code: 2, userInfo: [NSLocalizedDescriptionKey: "Response exceeded \(maxDownloadBytes) bytes"])
            states[dataTask.taskIdentifier] = st
            lock.unlock()
            dataTask.cancel()
            return
        }
        st.data.append(data)
        states[dataTask.taskIdentifier] = st
        lock.unlock()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        lock.lock()
        guard var st = states[task.taskIdentifier] else {
            lock.unlock()
            return
        }
        if st.error == nil, let error {
            st.error = error
        }
        states[task.taskIdentifier] = st
        let sem = st.sem
        lock.unlock()
        sem.signal()
    }
}

let sessionConfig = URLSessionConfiguration.ephemeral
sessionConfig.timeoutIntervalForRequest = 20
sessionConfig.timeoutIntervalForResource = 45
let fetchDelegate = BoundedFetchDelegate()
let session = URLSession(configuration: sessionConfig, delegate: fetchDelegate, delegateQueue: nil)

func httpGet(_ url: URL) throws -> Data {
    guard isAllowedURL(url) else {
        throw NSError(domain: "Fetcher", code: 1, userInfo: [NSLocalizedDescriptionKey: "Disallowed URL: \(url)"])
    }
    var req = URLRequest(url: url)
    req.setValue(userAgent, forHTTPHeaderField: "User-Agent")

    for attempt in 1...4 {
        let sem = DispatchSemaphore(value: 0)
        let task = session.dataTask(with: req)
        fetchDelegate.register(taskID: task.taskIdentifier, sem: sem)
        task.resume()
        sem.wait()
        let (outData, outResp, outErr) = fetchDelegate.finish(taskID: task.taskIdentifier)

        if let http = outResp as? HTTPURLResponse {
            if http.statusCode == 429 || (500...599).contains(http.statusCode) {
                let waitSec = Double(attempt) * 2.0
                print("  [retry \(attempt)] HTTP \(http.statusCode) for \(url.host ?? ""), waiting \(waitSec)s...")
                Thread.sleep(forTimeInterval: waitSec)
                continue
            }
            guard (200...299).contains(http.statusCode) else {
                throw NSError(domain: "Fetcher", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode) for \(url)"])
            }
        }
        if let err = outErr {
            if (err as NSError).domain == "Fetcher" { throw err }
            if attempt < 4 {
                Thread.sleep(forTimeInterval: Double(attempt) * 1.5)
                continue
            }
            throw err
        }
        guard let data = outData, !data.isEmpty, data.count <= maxDownloadBytes else {
            throw NSError(domain: "Fetcher", code: 2, userInfo: [NSLocalizedDescriptionKey: "Empty or oversized response (\(outData?.count ?? 0) bytes) for \(url)"])
        }
        return data
    }
    throw NSError(domain: "Fetcher", code: 3, userInfo: [NSLocalizedDescriptionKey: "Exhausted retries for \(url)"])
}

func wikipediaPageImage(title: String) throws -> String? {
    var comps = URLComponents(string: "https://en.wikipedia.org/w/api.php")!
    comps.queryItems = [
        URLQueryItem(name: "action", value: "query"),
        URLQueryItem(name: "titles", value: title),
        URLQueryItem(name: "redirects", value: "1"),
        URLQueryItem(name: "prop", value: "pageimages"),
        URLQueryItem(name: "piprop", value: "name"),
        URLQueryItem(name: "format", value: "json")
    ]
    let data = try httpGet(comps.url!)
    guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          let query = json["query"] as? [String: Any],
          let pages = query["pages"] as? [String: Any] else {
        return nil
    }
    for (_, val) in pages {
        if let page = val as? [String: Any], let name = page["pageimage"] as? String {
            return name
        }
    }
    return nil
}

struct CommonsInfo {
    let fileTitle: String
    let downloadURL: URL
    let sourceURL: String
    let mime: String
    let license: String
    let artist: String
}

func commonsImageInfo(fileName: String) throws -> CommonsInfo? {
    let normalized = fileName.hasPrefix("File:") ? fileName : "File:\(fileName)"
    var comps = URLComponents(string: "https://commons.wikimedia.org/w/api.php")!
    comps.queryItems = [
        URLQueryItem(name: "action", value: "query"),
        URLQueryItem(name: "titles", value: normalized),
        URLQueryItem(name: "prop", value: "imageinfo"),
        URLQueryItem(name: "iiprop", value: "url|size|mime|extmetadata"),
        URLQueryItem(name: "iiurlwidth", value: "1024"),
        URLQueryItem(name: "format", value: "json")
    ]
    let data = try httpGet(comps.url!)
    guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          let query = json["query"] as? [String: Any],
          let pages = query["pages"] as? [String: Any] else {
        return nil
    }
    for (pageID, val) in pages {
        guard pageID != "-1",
              let page = val as? [String: Any],
              let title = page["title"] as? String,
              let infos = page["imageinfo"] as? [[String: Any]],
              let info = infos.first else {
            continue
        }
        let mime = (info["mime"] as? String ?? "").lowercased()
        let thumbURLStr = (info["thumburl"] as? String) ?? (info["url"] as? String)
        let descURLStr = (info["descriptionurl"] as? String) ?? ""
        guard let dlStr = thumbURLStr, let dlURL = URL(string: dlStr) else { continue }

        let ext = info["extmetadata"] as? [String: Any] ?? [:]
        func metaValue(_ key: String) -> String {
            guard let obj = ext[key] as? [String: Any], let raw = obj["value"] as? String else { return "" }
            return cleanHTML(raw)
        }
        let license = metaValue("LicenseShortName")
        let artist = metaValue("Artist").isEmpty ? metaValue("Credit") : metaValue("Artist")
        return CommonsInfo(
            fileTitle: title,
            downloadURL: dlURL,
            sourceURL: descURLStr,
            mime: mime,
            license: license,
            artist: artist
        )
    }
    return nil
}

func cleanHTML(_ raw: String) -> String {
    var s = raw.replacingOccurrences(of: #"<[^>]+>"#, with: " ", options: .regularExpression)
    let entities: [(String, String)] = [
        ("&amp;", "&"), ("&quot;", "\""), ("&#039;", "'"), ("&apos;", "'"),
        ("&lt;", "<"), ("&gt;", ">"), ("&nbsp;", " "), ("&#160;", " "),
        ("&#8211;", "–"), ("&#8212;", "—"), ("&ndash;", "–"), ("&mdash;", "—")
    ]
    for (k, v) in entities { s = s.replacingOccurrences(of: k, with: v) }
    s = s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
    return s
}

func shortenCredit(_ raw: String) -> String {
    var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.isEmpty { return "Wikimedia Commons" }
    for prefix in [
        "This Photo was taken by ",
        "Photo by ", "Photograph by ", "Image by ",
        "Original uploader was ", "Created by ",
        "autor fotografie ", "gravure sur bois de ", "User:"
    ] {
        if s.lowercased().hasPrefix(prefix.lowercased()) {
            s = String(s.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
        }
    }
    // Trim common Commons boilerplate suffixes
    for cutoff in [" . Feel fre", " Original uploader", " numérisée", ", http://", ", https://", " http://", " https://", " from "] {
        if let r = s.range(of: cutoff, options: .caseInsensitive), r.lowerBound > s.startIndex {
            s = String(s[..<r.lowerBound])
        }
    }
    s = s.replacingOccurrences(of: #"\s*\(talk\)"#, with: "", options: [.regularExpression, .caseInsensitive])
    s = s.replacingOccurrences(of: #"\s*at English Wikipedia.*"#, with: "", options: [.regularExpression, .caseInsensitive])
    s = s.replacingOccurrences(of: #"\s*,\s*$"#, with: "", options: .regularExpression)
    if s.lowercased() == "unknown author unknown author" { s = "Unknown author" }
    if s.contains("Johns Hopkins University Applied Physics") { s = "NASA / JHUAPL / SwRI" }
    if s.count > 48 {
        s = String(s.prefix(47)).trimmingCharacters(in: .whitespaces) + "…"
    }
    return s.isEmpty ? "Wikimedia Commons" : s
}

func isAllowedLicense(_ license: String) -> Bool {
    let l = license.lowercased()
    if l.isEmpty { return false }
    if l.contains("non-commercial") || l.contains("-nc") || l.contains("no-deriv") || l.contains("-nd") || l.contains("fair use") || l.contains("non-free") {
        return false
    }
    let allowedTokens = ["public domain", "pd", "cc0", "cc-zero", "cc by", "cc-by", "copyrighted free use", "attribution", "gfdl", "fal", "nasa", "usgov"]
    return allowedTokens.contains { l.contains($0) }
}

func normalizeLicense(_ raw: String) -> String {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    let low = trimmed.lowercased()
    if low == "public domain" || low.hasPrefix("pd-") || low == "pd" { return "Public Domain" }
    if low.contains("cc0") { return "CC0" }
    return trimmed
}

func writeResizedJPEG(from data: Data, to outURL: URL) throws -> (width: Int, height: Int, bytes: Int) {
    guard let src = CGImageSourceCreateWithData(data as CFData, nil),
          let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
          let rawW = props[kCGImagePropertyPixelWidth] as? Int,
          let rawH = props[kCGImagePropertyPixelHeight] as? Int else {
        throw NSError(domain: "Fetcher", code: 10, userInfo: [NSLocalizedDescriptionKey: "Failed to decode image data"])
    }
    guard rawW >= 320 && rawH >= 240 else {
        throw NSError(domain: "Fetcher", code: 11, userInfo: [NSLocalizedDescriptionKey: "Image too small: \(rawW)x\(rawH)"])
    }
    // Apply EXIF orientation while downscaling directly via ImageIO thumbnail API.
    let thumbOpts: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: maxEdge,
        kCGImageSourceShouldCacheImmediately: true
    ]
    guard let cgImg = CGImageSourceCreateThumbnailAtIndex(src, 0, thumbOpts as CFDictionary) else {
        throw NSError(domain: "Fetcher", code: 12, userInfo: [NSLocalizedDescriptionKey: "Failed to create oriented thumbnail"])
    }
    let dstW = cgImg.width
    let dstH = cgImg.height

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: dstW,
        height: dstH,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else {
        throw NSError(domain: "Fetcher", code: 12, userInfo: [NSLocalizedDescriptionKey: "Failed to create CGContext"])
    }
    // Paint dark neutral background in case source PNG had alpha transparency
    ctx.setFillColor(red: 0.04, green: 0.06, blue: 0.10, alpha: 1.0)
    ctx.fill(CGRect(x: 0, y: 0, width: dstW, height: dstH))
    ctx.draw(cgImg, in: CGRect(x: 0, y: 0, width: dstW, height: dstH))
    guard let resized = ctx.makeImage() else {
        throw NSError(domain: "Fetcher", code: 13, userInfo: [NSLocalizedDescriptionKey: "Failed to produce resized CGImage"])
    }

    let dstData = NSMutableData()
    guard let dest = CGImageDestinationCreateWithData(dstData, UTType.jpeg.identifier as CFString, 1, nil) else {
        throw NSError(domain: "Fetcher", code: 14, userInfo: [NSLocalizedDescriptionKey: "Failed to create JPEG destination"])
    }
    CGImageDestinationAddImage(dest, resized, [
        kCGImageDestinationLossyCompressionQuality: jpegQuality
    ] as CFDictionary)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "Fetcher", code: 15, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize JPEG"])
    }
    try (dstData as Data).write(to: outURL, options: .atomic)
    return (dstW, dstH, dstData.length)
}

// Load existing credits for resumable runs
var creditMap: [String: CreditEntry] = [:]
if let existing = try? Data(contentsOf: creditsFile),
   let decoded = try? JSONDecoder().decode([CreditEntry].self, from: existing) {
    for entry in decoded { creditMap[entry.id] = entry }
}

var failures: [(String, String)] = []
var fetchedCount = 0
var skippedCount = 0

for src in sources {
    if let onlyIDs, !onlyIDs.contains(src.id) { continue }
    let outURL = outDir.appendingPathComponent("\(src.id).jpg")
    if !force && onlyIDs == nil && fm.fileExists(atPath: outURL.path) {
        skippedCount += 1
        continue
    }

    do {
        let fileName: String
        if let pref = src.preferredFile {
            fileName = pref
        } else if let lead = try wikipediaPageImage(title: src.wikiTitle) {
            fileName = lead
        } else {
            throw NSError(domain: "Fetcher", code: 20, userInfo: [NSLocalizedDescriptionKey: "No Wikipedia pageimage for '\(src.wikiTitle)'"])
        }

        Thread.sleep(forTimeInterval: 0.12)
        guard let info = try commonsImageInfo(fileName: fileName) else {
            throw NSError(domain: "Fetcher", code: 21, userInfo: [NSLocalizedDescriptionKey: "Not found on Commons: \(fileName)"])
        }
        guard info.mime == "image/jpeg" || info.mime == "image/png" || info.mime == "image/webp" else {
            throw NSError(domain: "Fetcher", code: 22, userInfo: [NSLocalizedDescriptionKey: "Unsupported MIME \(info.mime) for \(info.fileTitle)"])
        }
        guard isAllowedLicense(info.license) else {
            throw NSError(domain: "Fetcher", code: 23, userInfo: [NSLocalizedDescriptionKey: "Disallowed/missing license '\(info.license)' for \(info.fileTitle)"])
        }

        Thread.sleep(forTimeInterval: 0.12)
        let rawBytes = try httpGet(info.downloadURL)
        let result = try writeResizedJPEG(from: rawBytes, to: outURL)
        let aspect = (Double(result.width) / Double(result.height) * 100.0).rounded() / 100.0
        let entry = CreditEntry(
            id: src.id,
            file: info.fileTitle,
            width: result.width,
            height: result.height,
            bytes: result.bytes,
            aspect: aspect,
            credit: shortenCredit(info.artist),
            license: normalizeLicense(info.license),
            sourceURL: info.sourceURL
        )
        creditMap[src.id] = entry
        fetchedCount += 1
        print(String(format: "OK %-24s %4dx%-4d (%5.1f KB, ar %.2f) [%@] %@ — %@",
                     (src.id as NSString).utf8String!, result.width, result.height,
                     Double(result.bytes) / 1024.0, aspect, entry.license, entry.credit, info.fileTitle))
    } catch {
        let msg = error.localizedDescription
        failures.append((src.id, msg))
        print("FAIL \(src.id): \(msg)")
    }
}

let orderedEntries = sources.compactMap { creditMap[$0.id] }
let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
try encoder.encode(orderedEntries).write(to: creditsFile, options: .atomic)

let totalBytes = orderedEntries.reduce(0) { $0 + $1.bytes }
print(String(format: "\nDone: fetched %d, skipped %d, failed %d, total catalog %d/%d (%.2f MB).",
             fetchedCount, skippedCount, failures.count, orderedEntries.count, sources.count,
             Double(totalBytes) / (1024.0 * 1024.0)))
if fetchedCount > 0 {
    let resourcesDir = rootDir.appendingPathComponent("Sources/AtlasCore/Resources", isDirectory: true)
    let enumerator = fm.enumerator(
        at: resourcesDir,
        includingPropertiesForKeys: [.isRegularFileKey],
        options: [.skipsHiddenFiles]
    )
    var entries: [(relPath: String, url: URL)] = []
    let basePath = resourcesDir.standardizedFileURL.path + "/"
    while let url = enumerator?.nextObject() as? URL {
        guard (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
        let stdPath = url.standardizedFileURL.path
        guard stdPath.hasPrefix(basePath) else { continue }
        entries.append((String(stdPath.dropFirst(basePath.count)), url))
    }
    entries.sort { $0.relPath < $1.relPath }
    var lines: [String] = []
    for entry in entries {
        let data = try Data(contentsOf: entry.url)
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        lines.append("\(digest)  Sources/AtlasCore/Resources/\(entry.relPath)")
    }
    let manifestURL = rootDir.appendingPathComponent("Packaging/resources.sha256")
    try (lines.joined(separator: "\n") + "\n").write(to: manifestURL, atomically: true, encoding: .utf8)
    print("Updated Packaging/resources.sha256 (\(entries.count) assets)")
}
if !failures.isEmpty {
    print("Failures:")
    for (id, msg) in failures { print("  - \(id): \(msg)") }
    exit(1)
}
