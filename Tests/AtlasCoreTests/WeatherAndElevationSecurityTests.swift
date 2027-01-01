import Foundation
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
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {}
    override func stopLoading() {}
}

@Suite("Weather & Elevation Security", .serialized)
struct WeatherAndElevationSecurityTests {

    @Test("Rejects non-HTTPS, off-allowlist hosts, userinfo, and non-443 ports")
    func urlValidationRejectsUnsafeTargets() async {
        let http = SafeURLSession(additionalProtocolClasses: [MockSecurityURLProtocol.self])
        let badURLs = [
            "http://api.open-meteo.com/v1/forecast",
            "https://evil.example.com/payload.json",
            "https://user:pass@api.open-meteo.com/v1/forecast",
            "https://api.open-meteo.com:8443/v1/forecast",
            "file:///etc/passwd"
        ]
        for raw in badURLs {
            do {
                _ = try await http.fetchBounded(url: URL(string: raw)!, maxBytes: 1024)
                Issue.record("Expected rejection for \(raw)")
            } catch {
                // Expected security rejection
            }
        }
    }

    @Test("Blocks HTTP 302 redirects pointing to external unallowlisted hosts")
    func redirectBlocking() async {
        MockSecurityURLProtocol.handler = { req in
            let resp = HTTPURLResponse(
                url: req.url!,
                statusCode: 302,
                httpVersion: "HTTP/1.1",
                headerFields: ["Location": "https://attacker.example.org/steal"]
            )!
            return (resp, Data())
        }
        let http = SafeURLSession(additionalProtocolClasses: [MockSecurityURLProtocol.self])
        do {
            _ = try await http.fetchBounded(url: URL(string: "https://api.open-meteo.com/v1/forecast")!, maxBytes: 1024)
            Issue.record("Expected redirect to be blocked")
        } catch let err as SafeNetworkError {
            #expect(err == .cancelledRedirect)
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("Aborts payloads exceeding maxBytes cap")
    func maxBytesCapEnforced() async {
        MockSecurityURLProtocol.handler = { req in
            let resp = HTTPURLResponse(
                url: req.url!,
                statusCode: 200,
                httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json"]
            )!
            return (resp, Data(repeating: 0x41, count: 4096))
        }
        let http = SafeURLSession(additionalProtocolClasses: [MockSecurityURLProtocol.self])
        do {
            _ = try await http.fetchBounded(url: URL(string: "https://api.open-meteo.com/v1/forecast")!, maxBytes: 512, expectedContentTypePrefix: "application/json")
            Issue.record("Expected size cap rejection")
        } catch let err as SafeNetworkError {
            #expect(err == .responseTooLarge(limit: 512))
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("Malformed JSON and fake PNG safely fall back offline without crashing")
    func gracefulOfflineFallback() async {
        MockSecurityURLProtocol.handler = { req in
            let ct = req.url!.host!.contains("gibs") ? "image/png" : "application/json"
            let resp = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": ct])!
            return (resp, Data("garbage-not-valid".utf8))
        }
        let http = SafeURLSession(additionalProtocolClasses: [MockSecurityURLProtocol.self])
        let svc = WeatherService(http: http)
        let precip = await svc.fetchGlobalPrecipitationPNG()
        #expect(precip == nil)
        let grid = await svc.fetchGlobalWeatherGrid()
        #expect(!grid.isLive)
        #expect(grid.rgbaBytes.count == grid.width * grid.height * 4)
        let elev = await svc.fetchPreciseElevations(points: [GeoPoint(lat: 27.98, lon: 86.92)])
        #expect(elev == nil)
    }

    @Test("Rejects out-of-range temperatures, humidity, and elevations in API responses")
    func schemaBoundsValidation() async {
        MockSecurityURLProtocol.handler = { req in
            let body = req.url!.path.contains("elevation")
                ? #"{"elevation":[99999.0]}"#
                : #"{"current":{"temperature_2m":999.0,"relative_humidity_2m":50,"weather_code":0,"wind_speed_10m":12}}"#
            let resp = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
            return (resp, Data(body.utf8))
        }
        let svc = WeatherService(http: SafeURLSession(additionalProtocolClasses: [MockSecurityURLProtocol.self]))
        let cw = await svc.fetchCapitalWeather(countryISO: "USA", lat: 38.9, lon: -77.0)
        #expect(cw == nil)
        let elev = await svc.fetchPreciseElevations(points: [GeoPoint(lat: 27.98, lon: 86.92)])
        #expect(elev == nil)

        for badHumidity in ["-10", "150"] {
            MockSecurityURLProtocol.handler = { req in
                let body = #"{"current":{"temperature_2m":21.0,"relative_humidity_2m":"# + badHumidity + #","weather_code":0,"wind_speed_10m":10}}"#
                let resp = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
                return (resp, Data(body.utf8))
            }
            let badCW = await svc.fetchCapitalWeather(countryISO: "FRA", lat: 48.85, lon: 2.35)
            #expect(badCW == nil)
        }
    }

    @Test("Cancelling a Swift Task aborts in-flight SafeURLSession fetch with CancellationError")
    func taskCancellationAbortsFetch() async {
        let http = SafeURLSession(additionalProtocolClasses: [HangingURLProtocol.self])
        let task = Task {
            try await http.fetchBounded(url: URL(string: "https://api.open-meteo.com/v1/forecast")!, maxBytes: 1024)
        }
        try? await Task.sleep(for: .milliseconds(25))
        task.cancel()
        do {
            _ = try await task.value
            Issue.record("Expected CancellationError")
        } catch is CancellationError {
            // Expected cancellation propagation
        } catch {
            Issue.record("Expected CancellationError, got \(error)")
        }
    }
}
