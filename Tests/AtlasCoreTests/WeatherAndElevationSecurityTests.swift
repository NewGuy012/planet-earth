import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import os
import Testing
@testable import AtlasCore

private final class MockSecurityURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            if response.statusCode == 302,
               let loc = response.value(forHTTPHeaderField: "Location"),
               let target = URL(string: loc) {
                var redirectReq = URLRequest(url: target)
                redirectReq.httpMethod = "GET"
                client?.urlProtocol(self, wasRedirectedTo: redirectReq, redirectResponse: response)
                return
            }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private final class HangingURLProtocol: URLProtocol, @unchecked Sendable {
    static let started = OSAllocatedUnfairLock(initialState: false)
    static let stopped = OSAllocatedUnfairLock(initialState: false)

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() { Self.started.withLock { $0 = true } }
    override func stopLoading() { Self.stopped.withLock { $0 = true } }
}

private final class DelayedSecurityURLProtocol: URLProtocol, @unchecked Sendable {
    static let hits = OSAllocatedUnfairLock(initialState: 0)
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?
    private let cancelled = OSAllocatedUnfairLock(initialState: false)

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.hits.withLock { $0 += 1 }
        let req = request
        DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(20)) { [weak self] in
            guard let self, !self.cancelled.withLock({ $0 }) else { return }
            guard let handler = Self.handler else {
                self.client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
                return
            }
            do {
                let (response, data) = try handler(req)
                self.client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                self.client?.urlProtocol(self, didLoad: data)
                self.client?.urlProtocolDidFinishLoading(self)
            } catch {
                self.client?.urlProtocol(self, didFailWithError: error)
            }
        }
    }

    override func stopLoading() {
        cancelled.withLock { $0 = true }
    }
}

private func makeTinyPNG(width: Int = 2, height: Int = 2) -> Data? {
    guard let ctx = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ), let img = ctx.makeImage() else { return nil }
    let data = NSMutableData()
    guard let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(dest, img, nil)
    return CGImageDestinationFinalize(dest) ? (data as Data) : nil
}

@Suite("Weather & Elevation Security", .serialized)
struct WeatherAndElevationSecurityTests {

    @Test("Rejects non-HTTPS, off-allowlist hosts, userinfo, and non-443 ports")
    func urlValidationRejectsUnsafeTargets() async throws {
        let http = SafeURLSession(additionalProtocolClasses: [MockSecurityURLProtocol.self])
        let badURLs = [
            "http://api.open-meteo.com/v1/forecast",
            "https://evil.example.com/payload.json",
            "https://user:pass@api.open-meteo.com/v1/forecast",
            "https://api.open-meteo.com:8443/v1/forecast",
            "file:///etc/passwd"
        ]
        for raw in badURLs {
            let url = try #require(URL(string: raw))
            do {
                _ = try await http.fetchBounded(url: url, maxBytes: 1024)
                Issue.record("Expected rejection for \(raw)")
            } catch {
                // Expected security rejection
            }
        }
    }

    @Test("Blocks HTTP 302 redirects to unallowlisted hosts or HTTP downgrade")
    func redirectBlocking() async throws {
        defer { MockSecurityURLProtocol.handler = nil }
        let apiURL = try #require(URL(string: "https://api.open-meteo.com/v1/forecast"))
        let http = SafeURLSession(additionalProtocolClasses: [MockSecurityURLProtocol.self])
        for target in ["https://attacker.example.org/steal", "http://api.open-meteo.com/v1/forecast"] {
            MockSecurityURLProtocol.handler = { req in
                let resp = try #require(HTTPURLResponse(
                    url: req.url ?? apiURL, statusCode: 302, httpVersion: "HTTP/1.1",
                    headerFields: ["Location": target]
                ))
                return (resp, Data())
            }
            do {
                _ = try await http.fetchBounded(url: apiURL, maxBytes: 1024)
                Issue.record("Expected redirect to be blocked for \(target)")
            } catch let err as SafeNetworkError {
                #expect(err == .cancelledRedirect)
            }
        }

        // Allowed 302 redirect to another allowlisted HTTPS endpoint succeeds
        let redirectedURL = "https://api.open-meteo.com/v1/forecast?v=2"
        MockSecurityURLProtocol.handler = { req in
            if req.url?.absoluteString == redirectedURL {
                let resp = try #require(HTTPURLResponse(
                    url: req.url ?? apiURL, statusCode: 200, httpVersion: "HTTP/1.1",
                    headerFields: ["Content-Type": "application/json; charset=utf-8"]
                ))
                return (resp, Data(#"{"ok":true}"#.utf8))
            }
            let resp = try #require(HTTPURLResponse(
                url: req.url ?? apiURL, statusCode: 302, httpVersion: "HTTP/1.1",
                headerFields: ["Location": redirectedURL]
            ))
            return (resp, Data())
        }
        let redirectedData = try await http.fetchBounded(url: apiURL, maxBytes: 1024, expectedMediaType: "application/json")
        #expect(redirectedData == Data(#"{"ok":true}"#.utf8))
    }

    @Test("Enforces maxBytes, Content-Length, HTTP status, and exact MIME media-type checks")
    func responseBoundsAndHeadersEnforced() async throws {
        defer { MockSecurityURLProtocol.handler = nil }
        let apiURL = try #require(URL(string: "https://api.open-meteo.com/v1/forecast"))
        let http = SafeURLSession(additionalProtocolClasses: [MockSecurityURLProtocol.self])

        // Oversized streaming body
        MockSecurityURLProtocol.handler = { req in
            let resp = try #require(HTTPURLResponse(url: req.url ?? apiURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]))
            return (resp, Data(repeating: 0x41, count: 4096))
        }
        await #expect(throws: SafeNetworkError.responseTooLarge(limit: 512)) {
            _ = try await http.fetchBounded(url: apiURL, maxBytes: 512, expectedMediaType: "application/json")
        }

        // Oversized Content-Length header
        MockSecurityURLProtocol.handler = { req in
            let resp = try #require(HTTPURLResponse(url: req.url ?? apiURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json", "Content-Length": "999999"]))
            return (resp, Data("{}".utf8))
        }
        await #expect(throws: SafeNetworkError.responseTooLarge(limit: 512)) {
            _ = try await http.fetchBounded(url: apiURL, maxBytes: 512, expectedMediaType: "application/json")
        }

        // HTTP error status
        MockSecurityURLProtocol.handler = { req in
            let resp = try #require(HTTPURLResponse(url: req.url ?? apiURL, statusCode: 503, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]))
            return (resp, Data())
        }
        await #expect(throws: SafeNetworkError.httpStatus(503)) {
            _ = try await http.fetchBounded(url: apiURL, maxBytes: 512)
        }

        // Prefix-spoofed MIME type rejected while "; charset=utf-8" is accepted
        MockSecurityURLProtocol.handler = { req in
            let resp = try #require(HTTPURLResponse(url: req.url ?? apiURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json-evil"]))
            return (resp, Data("{}".utf8))
        }
        await #expect(throws: SafeNetworkError.invalidContentType("application/json-evil")) {
            _ = try await http.fetchBounded(url: apiURL, maxBytes: 512, expectedMediaType: "application/json")
        }

        MockSecurityURLProtocol.handler = { req in
            let resp = try #require(HTTPURLResponse(url: req.url ?? apiURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json; charset=utf-8"]))
            return (resp, Data("{}".utf8))
        }
        let okData = try await http.fetchBounded(url: apiURL, maxBytes: 512, expectedMediaType: "application/json")
        #expect(okData == Data("{}".utf8))

        // Invalid maxBytes bounds (<= 0 and > 10 MB hard ceiling)
        await #expect(throws: SafeNetworkError.responseTooLarge(limit: 0)) {
            _ = try await http.fetchBounded(url: apiURL, maxBytes: 0)
        }
        await #expect(throws: SafeNetworkError.responseTooLarge(limit: 10_000_001)) {
            _ = try await http.fetchBounded(url: apiURL, maxBytes: 10_000_001)
        }
    }

    @Test("Validates PNG IHDR bounds, accepts valid PNG, and safely falls back on malformed payloads")
    func pngAndGracefulOfflineFallback() async throws {
        defer { MockSecurityURLProtocol.handler = nil }
        let validPNG = try #require(makeTinyPNG(width: 4, height: 2))
        #expect(WeatherService.isValidPNG(validPNG))

        // IHDR dimension bomb (10000 x 10000) must fail
        var bombPNG = validPNG
        bombPNG.replaceSubrange(16..<20, with: withUnsafeBytes(of: UInt32(10_000).bigEndian) { Array($0) })
        bombPNG.replaceSubrange(20..<24, with: withUnsafeBytes(of: UInt32(10_000).bigEndian) { Array($0) })
        #expect(!WeatherService.isValidPNG(bombPNG))

        MockSecurityURLProtocol.handler = { req in
            let host = req.url?.host ?? ""
            let ct = host.contains("gibs") ? "image/png" : "application/json"
            let resp = try #require(HTTPURLResponse(url: req.url ?? WeatherService.gibsPrecipURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": ct]))
            return (resp, Data("garbage-not-valid".utf8))
        }
        let svc = WeatherService(http: SafeURLSession(additionalProtocolClasses: [MockSecurityURLProtocol.self]))
        #expect(await svc.fetchGlobalPrecipitationPNG() == nil)
        let grid = await svc.fetchGlobalWeatherGrid()
        #expect(!grid.isLive && grid.rgbaBytes.count == grid.width * grid.height * 4)
        #expect(await svc.fetchPreciseElevations(points: [GeoPoint(lat: 27.98, lon: 86.92)]) == nil)
    }

    @Test("Rejects out-of-range weather/elevation values, >48 points, length mismatch, and bounds cache at 256")
    func schemaBoundsAndCacheEviction() async throws {
        defer { MockSecurityURLProtocol.handler = nil }
        let svc = WeatherService(http: SafeURLSession(additionalProtocolClasses: [MockSecurityURLProtocol.self]))

        // Out-of-range temperature and wind
        let badPayloads = [
            #"{"current":{"temperature_2m":999.0,"weather_code":0,"wind_speed_10m":12}}"#,
            #"{"current":{"temperature_2m":21.0,"weather_code":0,"wind_speed_10m":999}}"#
        ]
        for (idx, body) in badPayloads.enumerated() {
            MockSecurityURLProtocol.handler = { req in
                let resp = try #require(HTTPURLResponse(url: req.url ?? WeatherService.gibsPrecipURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]))
                return (resp, Data(body.utf8))
            }
            #expect(await svc.fetchCapitalWeather(countryISO: "B\(idx)", lat: 48.85, lon: 2.35) == nil)
        }

        // Elevation bounds, length mismatch, and >48 points guard
        MockSecurityURLProtocol.handler = { req in
            let body = #"{"elevation":[99999.0]}"#
            let resp = try #require(HTTPURLResponse(url: req.url ?? WeatherService.gibsPrecipURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]))
            return (resp, Data(body.utf8))
        }
        #expect(await svc.fetchPreciseElevations(points: [GeoPoint(lat: 27.98, lon: 86.92)]) == nil)
        #expect(await svc.fetchPreciseElevations(points: [GeoPoint(lat: 0, lon: 0), GeoPoint(lat: 1, lon: 1)]) == nil)
        let tooMany = (0..<49).map { GeoPoint(lat: Double($0) * 0.1, lon: 0) }
        #expect(await svc.fetchPreciseElevations(points: tooMany) == nil)

        // All-nil weather grid cells must fall back offline (isLive == false)
        let nilGridItems = (0..<72).map { _ in #"{"current":{"temperature_2m":null,"cloud_cover":null}}"# }.joined(separator: ",")
        MockSecurityURLProtocol.handler = { req in
            let resp = try #require(HTTPURLResponse(url: req.url ?? WeatherService.gibsPrecipURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]))
            return (resp, Data("[\(nilGridItems)]".utf8))
        }
        let nilGrid = await svc.fetchGlobalWeatherGrid()
        #expect(!nilGrid.isLive && nilGrid.rgbaBytes.count == 12 * 6 * 4)

        // Valid grid encoding bounds
        let liveGridItems = (0..<72).map { _ in #"{"current":{"temperature_2m":0,"cloud_cover":50}}"# }.joined(separator: ",")
        MockSecurityURLProtocol.handler = { req in
            let resp = try #require(HTTPURLResponse(url: req.url ?? WeatherService.gibsPrecipURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]))
            return (resp, Data("[\(liveGridItems)]".utf8))
        }
        let grid = await svc.fetchGlobalWeatherGrid()
        #expect(grid.isLive && grid.rgbaBytes.count == 12 * 6 * 4)

        // Out-of-bounds / non-finite coordinates are rejected before hitting network
        let oobHits = OSAllocatedUnfairLock(initialState: 0)
        MockSecurityURLProtocol.handler = { req in
            oobHits.withLock { $0 += 1 }
            let resp = try #require(HTTPURLResponse(url: req.url ?? WeatherService.gibsPrecipURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]))
            return (resp, Data(#"{"current":{"temperature_2m":20,"weather_code":1,"wind_speed_10m":12}}"#.utf8))
        }
        #expect(await svc.fetchCapitalWeather(countryISO: "OOB1", lat: 91, lon: 0) == nil)
        #expect(await svc.fetchCapitalWeather(countryISO: "OOB2", lat: .nan, lon: 0) == nil)
        #expect(await svc.fetchCapitalWeather(countryISO: "OOB3", lat: 0, lon: 181) == nil)
        #expect(oobHits.withLock { $0 } == 0)

        // 256-entry capital cache eviction: most recent entry stays cached while oldest entry is evicted & re-fetched
        let hits = OSAllocatedUnfairLock(initialState: 0)
        MockSecurityURLProtocol.handler = { req in
            hits.withLock { $0 += 1 }
            let resp = try #require(HTTPURLResponse(url: req.url ?? WeatherService.gibsPrecipURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]))
            return (resp, Data(#"{"current":{"temperature_2m":20,"weather_code":1,"wind_speed_10m":12}}"#.utf8))
        }
        for i in 0..<260 {
            _ = await svc.fetchCapitalWeather(countryISO: "C\(i)", lat: 0, lon: 0)
        }
        #expect(hits.withLock { $0 } == 260)
        // C259 must be served from cache (no network hit)
        #expect(await svc.fetchCapitalWeather(countryISO: "C259", lat: 0, lon: 0) != nil)
        #expect(hits.withLock { $0 } == 260)
        // Evicted oldest key C0 must re-fetch from network
        #expect(await svc.fetchCapitalWeather(countryISO: "C0", lat: 0, lon: 0) != nil)
        #expect(hits.withLock { $0 } == 261)
    }

    @Test("Temporary SafeURLSession stays alive across await and WeatherService coalesces & cancels in-flight fetches")
    func sessionLifetimeCoalescingAndCancellation() async throws {
        defer { DelayedSecurityURLProtocol.handler = nil }
        let apiURL = try #require(URL(string: "https://api.open-meteo.com/v1/forecast"))
        let validPNG = try #require(makeTinyPNG(width: 4, height: 2))

        // Temporary SafeURLSession instance must not deinit and cancel mid-flight across async suspension
        DelayedSecurityURLProtocol.hits.withLock { $0 = 0 }
        DelayedSecurityURLProtocol.handler = { req in
            let resp = try #require(HTTPURLResponse(url: req.url ?? apiURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]))
            return (resp, Data("{}".utf8))
        }
        let ephemeralData = try await SafeURLSession(additionalProtocolClasses: [DelayedSecurityURLProtocol.self])
            .fetchBounded(url: apiURL, maxBytes: 1024, expectedMediaType: "application/json")
        #expect(ephemeralData == Data("{}".utf8))

        // Concurrent WeatherService precipitation requests coalesce into a single network call
        DelayedSecurityURLProtocol.hits.withLock { $0 = 0 }
        DelayedSecurityURLProtocol.handler = { req in
            let resp = try #require(HTTPURLResponse(url: req.url ?? WeatherService.gibsPrecipURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "image/png"]))
            return (resp, validPNG)
        }
        let coalescedSvc = WeatherService(http: SafeURLSession(additionalProtocolClasses: [DelayedSecurityURLProtocol.self]))
        async let p1 = coalescedSvc.fetchGlobalPrecipitationPNG()
        async let p2 = coalescedSvc.fetchGlobalPrecipitationPNG()
        let (r1, r2) = await (p1, p2)
        #expect(r1 == validPNG && r2 == validPNG)
        #expect(DelayedSecurityURLProtocol.hits.withLock { $0 } == 1)

        // Cancelling the sole WeatherService caller aborts the underlying URLSession task
        HangingURLProtocol.started.withLock { $0 = false }
        HangingURLProtocol.stopped.withLock { $0 = false }
        let cancelSvc = WeatherService(http: SafeURLSession(additionalProtocolClasses: [HangingURLProtocol.self]))
        let cancelTask = Task { await cancelSvc.fetchGlobalPrecipitationPNG() }
        for _ in 0..<100 where !HangingURLProtocol.started.withLock({ $0 }) {
            try? await Task.sleep(for: .milliseconds(5))
        }
        cancelTask.cancel()
        #expect(await cancelTask.value == nil)
        for _ in 0..<50 where !HangingURLProtocol.stopped.withLock({ $0 }) {
            try? await Task.sleep(for: .milliseconds(5))
        }
        #expect(HangingURLProtocol.stopped.withLock { $0 })
    }

    @Test("Cancelling a Swift Task aborts in-flight SafeURLSession fetch with CancellationError")
    func taskCancellationAbortsFetch() async throws {
        HangingURLProtocol.started.withLock { $0 = false }
        HangingURLProtocol.stopped.withLock { $0 = false }
        let apiURL = try #require(URL(string: "https://api.open-meteo.com/v1/forecast"))
        let http = SafeURLSession(additionalProtocolClasses: [HangingURLProtocol.self])
        let task = Task {
            try await http.fetchBounded(url: apiURL, maxBytes: 1024)
        }
        for _ in 0..<100 where !HangingURLProtocol.started.withLock({ $0 }) {
            try? await Task.sleep(for: .milliseconds(5))
        }
        task.cancel()
        do {
            _ = try await task.value
            Issue.record("Expected CancellationError")
        } catch is CancellationError {
            // Expected cancellation propagation
        } catch {
            Issue.record("Expected CancellationError, got \(error)")
        }
        for _ in 0..<50 where !HangingURLProtocol.stopped.withLock({ $0 }) {
            try? await Task.sleep(for: .milliseconds(5))
        }
        #expect(HangingURLProtocol.stopped.withLock { $0 })
    }
}
