import Foundation

/// Enforces redirect caps, blocks unsafe redirect schemes/hosts, and strips credentials on cross-origin redirects.
public final class SafeRedirectDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    public let maxRedirects: Int
    public let allowPrivateHosts: Bool
    private let lock = NSLock()
    private var redirectCounts: [Int: Int] = [:]

    public init(maxRedirects: Int = 5, allowPrivateHosts: Bool = false) {
        self.maxRedirects = maxRedirects
        self.allowPrivateHosts = allowPrivateHosts
    }

    public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        let count = incrementAndGetRedirectCount(for: task.taskIdentifier)
        let sanitized = sanitizedRedirectRequest(
            originalURL: task.originalRequest?.url,
            newRequest: request,
            redirectCount: count
        )
        completionHandler(sanitized)
    }

    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        lock.lock()
        redirectCounts.removeValue(forKey: task.taskIdentifier)
        lock.unlock()
    }

    public func sanitizedRedirectRequest(
        originalURL: URL?,
        newRequest request: URLRequest,
        redirectCount: Int
    ) -> URLRequest? {
        guard redirectCount <= maxRedirects else {
            return nil
        }
        guard let targetURL = request.url else {
            return nil
        }
        guard case .success = URLValidator.validateNetworkURL(
            targetURL.absoluteString,
            allowPrivateHosts: allowPrivateHosts
        ) else {
            return nil
        }

        var sanitizedRequest = request
        if let originalURL, !isSameOrigin(originalURL, targetURL) {
            sanitizedRequest.setValue(nil, forHTTPHeaderField: "Authorization")
            sanitizedRequest.setValue(nil, forHTTPHeaderField: "Cookie")
        }
        return sanitizedRequest
    }

    private func incrementAndGetRedirectCount(for taskIdentifier: Int) -> Int {
        lock.lock()
        defer { lock.unlock() }
        let next = (redirectCounts[taskIdentifier] ?? 0) + 1
        redirectCounts[taskIdentifier] = next
        return next
    }

    public func isSameOrigin(_ a: URL, _ b: URL) -> Bool {
        let schemeA = a.scheme?.lowercased()
        let schemeB = b.scheme?.lowercased()
        let hostA = a.host?.lowercased()
        let hostB = b.host?.lowercased()
        let portA = a.port ?? defaultPort(for: schemeA)
        let portB = b.port ?? defaultPort(for: schemeB)
        return schemeA == schemeB && hostA == hostB && portA == portB
    }

    private func defaultPort(for scheme: String?) -> Int? {
        switch scheme {
        case "https": return 443
        case "http": return 80
        default: return nil
        }
    }
}

/// Shared async/await HTTP client with bounded response size, timeouts, cancellation, and typed AppError mapping.
public actor SafeHTTPClient {
    private let session: URLSession
    private let redirectDelegate: SafeRedirectDelegate
    private let defaultTimeout: TimeInterval

    public init(
        configuration: URLSessionConfiguration = .ephemeral,
        maxRedirects: Int = 5,
        allowPrivateHosts: Bool = false,
        defaultTimeout: TimeInterval = 30
    ) {
        let delegate = SafeRedirectDelegate(maxRedirects: maxRedirects, allowPrivateHosts: allowPrivateHosts)
        self.redirectDelegate = delegate
        self.defaultTimeout = defaultTimeout

        let config = configuration.copy() as? URLSessionConfiguration ?? configuration
        config.timeoutIntervalForRequest = defaultTimeout
        config.timeoutIntervalForResource = defaultTimeout * 2
        self.session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
    }

    public func fetchData(
        from url: URL,
        headers: [String: String] = [:],
        maxBytes: Int = 50 * 1024 * 1024,
        timeout: TimeInterval? = nil
    ) async throws -> (data: Data, response: HTTPURLResponse) {
        var request = URLRequest(url: url, timeoutInterval: timeout ?? defaultTimeout)
        request.httpMethod = "GET"
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }

        let data: Data
        let rawResponse: URLResponse
        do {
            (data, rawResponse) = try await session.data(for: request)
        } catch let error as URLError {
            throw mapURLError(error)
        } catch is CancellationError {
            throw AppError.cancelled
        } catch {
            throw AppError.unknown(LogRedactor.redact(message: error.localizedDescription))
        }

        guard let httpResponse = rawResponse as? HTTPURLResponse else {
            throw AppError.providerUnavailable(statusCode: nil)
        }

        if let expectedLength = Int(exactly: httpResponse.expectedContentLength),
           expectedLength > maxBytes {
            throw AppError.parsingLimitExceeded("Response size \(expectedLength) bytes exceeds \(maxBytes) bytes.")
        }

        guard data.count <= maxBytes else {
            throw AppError.parsingLimitExceeded("Response size \(data.count) bytes exceeds \(maxBytes) bytes.")
        }

        try validateHTTPStatus(httpResponse.statusCode)
        return (data, httpResponse)
    }

    private func validateHTTPStatus(_ statusCode: Int) throws {
        switch statusCode {
        case 200...299:
            return
        case 401, 403:
            throw AppError.authenticationFailed
        case 404:
            throw AppError.playlistNotFound
        case 429:
            throw AppError.rateLimited
        default:
            throw AppError.providerUnavailable(statusCode: statusCode)
        }
    }

    private func mapURLError(_ error: URLError) -> AppError {
        switch error.code {
        case .cancelled:
            return .cancelled
        case .timedOut:
            return .networkTimeout
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
            return .networkUnavailable
        default:
            return .providerUnavailable(statusCode: nil)
        }
    }
}
