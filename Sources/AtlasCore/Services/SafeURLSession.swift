import Foundation

public enum SafeNetworkError: Error, Equatable, Sendable {
    case insecureScheme
    case hostNotAllowed(String)
    case forbiddenURLComponent
    case invalidContentType(String)
    case responseTooLarge(limit: Int)
    case httpStatus(Int)
    case invalidPayload(String)
    case cancelledRedirect
}

public final class SafeURLSession: NSObject, @unchecked Sendable {
    public static let allowedHosts: Set<String> = [
        "gibs.earthdata.nasa.gov",
        "api.open-meteo.com"
    ]

    private let session: URLSession
    private let delegateProxy: RedirectAndBoundsDelegate

    public init(additionalProtocolClasses: [AnyClass]? = nil) {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.tlsMinimumSupportedProtocolVersion = .TLSv12
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 20
        if let classes = additionalProtocolClasses {
            config.protocolClasses = classes
        }
        let proxy = RedirectAndBoundsDelegate()
        self.delegateProxy = proxy
        self.session = URLSession(configuration: config, delegate: proxy, delegateQueue: nil)
        super.init()
    }

    deinit {
        session.invalidateAndCancel()
    }

    public static func validate(url: URL) throws {
        guard url.scheme?.lowercased() == "https" else {
            throw SafeNetworkError.insecureScheme
        }
        if url.user != nil || url.password != nil {
            throw SafeNetworkError.forbiddenURLComponent
        }
        if let port = url.port, port != 443 {
            throw SafeNetworkError.forbiddenURLComponent
        }
        guard let host = url.host?.lowercased(), allowedHosts.contains(host) else {
            throw SafeNetworkError.hostNotAllowed(url.host ?? "nil")
        }
    }

    public func fetchBounded(
        url: URL,
        maxBytes: Int,
        expectedContentTypePrefix: String? = nil
    ) async throws -> Data {
        try Self.validate(url: url)
        guard maxBytes > 0, maxBytes <= 10_000_000 else {
            throw SafeNetworkError.responseTooLarge(limit: maxBytes)
        }

        try Task.checkCancellation()
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        request.httpMethod = "GET"
        request.setValue("PlanetEarthAtlas/1.0 (macOS)", forHTTPHeaderField: "User-Agent")

        let task = session.dataTask(with: request)
        let taskID = task.taskIdentifier
        let proxy = delegateProxy
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let state = TaskBufferState(
                    maxBytes: maxBytes,
                    expectedContentTypePrefix: expectedContentTypePrefix,
                    continuation: continuation
                )
                proxy.register(state: state, for: taskID)
                if Task.isCancelled {
                    proxy.cancel(taskID: taskID, task: task)
                    return
                }
                task.resume()
            }
        } onCancel: {
            proxy.cancel(taskID: taskID, task: task)
        }
    }

    private final class TaskBufferState: @unchecked Sendable {
        let maxBytes: Int
        let expectedContentTypePrefix: String?
        var buffer = Data()
        var finished = false
        var continuation: CheckedContinuation<Data, Error>
        let lock = NSLock()

        init(maxBytes: Int, expectedContentTypePrefix: String?, continuation: CheckedContinuation<Data, Error>) {
            self.maxBytes = maxBytes
            self.expectedContentTypePrefix = expectedContentTypePrefix
            self.continuation = continuation
        }

        func finish(_ result: Result<Data, Error>) {
            lock.lock()
            guard !finished else {
                lock.unlock()
                return
            }
            finished = true
            let cont = continuation
            lock.unlock()
            cont.resume(with: result)
        }
    }

    private final class RedirectAndBoundsDelegate: NSObject, URLSessionDataDelegate, @unchecked Sendable {
        private var states: [Int: TaskBufferState] = [:]
        private let lock = NSLock()

        func register(state: TaskBufferState, for taskID: Int) {
            lock.lock()
            states[taskID] = state
            lock.unlock()
        }

        func cancel(taskID: Int, task: URLSessionTask) {
            removeState(for: taskID)?.finish(.failure(CancellationError()))
            task.cancel()
        }

        private func state(for taskID: Int) -> TaskBufferState? {
            lock.lock()
            defer { lock.unlock() }
            return states[taskID]
        }

        private func removeState(for taskID: Int) -> TaskBufferState? {
            lock.lock()
            defer { lock.unlock() }
            return states.removeValue(forKey: taskID)
        }

        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping (URLRequest?) -> Void
        ) {
            // Strictly block any redirect off our allowlist or downgraded from HTTPS.
            guard let target = request.url else {
                removeState(for: task.taskIdentifier)?.finish(.failure(SafeNetworkError.cancelledRedirect))
                completionHandler(nil)
                return
            }
            do {
                try SafeURLSession.validate(url: target)
                completionHandler(request)
            } catch {
                removeState(for: task.taskIdentifier)?.finish(.failure(SafeNetworkError.cancelledRedirect))
                completionHandler(nil)
            }
        }

        func urlSession(
            _ session: URLSession,
            dataTask: URLSessionDataTask,
            didReceive response: URLResponse,
            completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
        ) {
            guard let st = state(for: dataTask.taskIdentifier) else {
                completionHandler(.cancel)
                return
            }
            guard let http = response as? HTTPURLResponse else {
                removeState(for: dataTask.taskIdentifier)?.finish(.failure(SafeNetworkError.invalidPayload("Non-HTTP response")))
                completionHandler(.cancel)
                return
            }
            guard (200...299).contains(http.statusCode) else {
                removeState(for: dataTask.taskIdentifier)?.finish(.failure(SafeNetworkError.httpStatus(http.statusCode)))
                completionHandler(.cancel)
                return
            }
            if http.expectedContentLength > Int64(st.maxBytes) {
                removeState(for: dataTask.taskIdentifier)?.finish(.failure(SafeNetworkError.responseTooLarge(limit: st.maxBytes)))
                completionHandler(.cancel)
                return
            }
            if let expected = st.expectedContentTypePrefix?.lowercased() {
                let ct = (http.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
                if !ct.hasPrefix(expected) {
                    removeState(for: dataTask.taskIdentifier)?.finish(.failure(SafeNetworkError.invalidContentType(ct)))
                    completionHandler(.cancel)
                    return
                }
            }
            completionHandler(.allow)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
            guard let st = state(for: dataTask.taskIdentifier) else { return }
            st.lock.lock()
            let newCount = st.buffer.count + data.count
            if newCount > st.maxBytes {
                st.lock.unlock()
                removeState(for: dataTask.taskIdentifier)?.finish(.failure(SafeNetworkError.responseTooLarge(limit: st.maxBytes)))
                dataTask.cancel()
                return
            }
            st.buffer.append(data)
            st.lock.unlock()
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
            guard let st = removeState(for: task.taskIdentifier) else { return }
            if let error {
                st.finish(.failure(error))
            } else {
                st.lock.lock()
                let data = st.buffer
                st.lock.unlock()
                st.finish(.success(data))
            }
        }
    }
}
