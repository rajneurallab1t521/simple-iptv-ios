import Foundation
import IPTVCore

/// Isolated Xtream Codes API client using safe URLComponents construction and lenient JSON decoding.
public actor XtreamAPIClient {
    private let httpClient: SafeHTTPClient
    private let decoder = JSONDecoder()
    private let maxResponseBytes: Int

    public init(httpClient: SafeHTTPClient, maxResponseBytes: Int = 64 * 1024 * 1024) {
        self.httpClient = httpClient
        self.maxResponseBytes = maxResponseBytes
    }

    public func authenticate(serverURL: URL, username: String, password: String) async throws -> XtreamAuthResponse {
        let url = try buildPlayerAPIURL(serverURL: serverURL, username: username, password: password, action: nil)
        let (data, _) = try await httpClient.fetchData(from: url, maxBytes: maxResponseBytes)
        let authResponse: XtreamAuthResponse
        do {
            authResponse = try decoder.decode(XtreamAuthResponse.self, from: data)
        } catch {
            throw AppError.unsupportedPlaylistStructure
        }

        if let authFlag = authResponse.userInfo?.auth?.value, authFlag == 0 {
            throw AppError.authenticationFailed
        }
        if authResponse.userInfo == nil {
            throw AppError.authenticationFailed
        }
        return authResponse
    }

    public func fetchList<T: Decodable>(
        serverURL: URL,
        username: String,
        password: String,
        action: String,
        extraQueryItems: [URLQueryItem] = []
    ) async throws -> [T] {
        let url = try buildPlayerAPIURL(
            serverURL: serverURL,
            username: username,
            password: password,
            action: action,
            extraQueryItems: extraQueryItems
        )
        let (data, _) = try await httpClient.fetchData(from: url, maxBytes: maxResponseBytes)
        if data.isEmpty { return [] }

        if let array = try? decoder.decode([T].self, from: data) {
            return array
        }
        if let dict = try? decoder.decode([String: T].self, from: data) {
            return Array(dict.values)
        }
        throw AppError.unsupportedPlaylistStructure
    }

    public func fetchSeriesInfo(
        serverURL: URL,
        username: String,
        password: String,
        seriesId: String
    ) async throws -> XtreamSeriesInfoResponse {
        let url = try buildPlayerAPIURL(
            serverURL: serverURL,
            username: username,
            password: password,
            action: "get_series_info",
            extraQueryItems: [URLQueryItem(name: "series_id", value: seriesId)]
        )
        let (data, _) = try await httpClient.fetchData(from: url, maxBytes: maxResponseBytes)
        do {
            return try decoder.decode(XtreamSeriesInfoResponse.self, from: data)
        } catch {
            throw AppError.unsupportedPlaylistStructure
        }
    }

    public func buildPlayerAPIURL(
        serverURL: URL,
        username: String,
        password: String,
        action: String?,
        extraQueryItems: [URLQueryItem] = []
    ) throws -> URL {
        guard var components = URLComponents(url: serverURL, resolvingAgainstBaseURL: false) else {
            throw AppError.invalidURL("Invalid Xtream server URL.")
        }
        var path = components.path
        if path.hasSuffix("/") { path.removeLast() }
        components.path = "\(path)/player_api.php"

        var items = [
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: password)
        ]
        if let action {
            items.append(URLQueryItem(name: "action", value: action))
        }
        items.append(contentsOf: extraQueryItems)
        components.queryItems = items

        guard let url = components.url else {
            throw AppError.invalidURL("Failed to construct Xtream API URL.")
        }
        return url
    }

    public func buildXMLTVURL(serverURL: URL, username: String, password: String) -> URL? {
        guard var components = URLComponents(url: serverURL, resolvingAgainstBaseURL: false) else {
            return nil
        }
        var path = components.path
        if path.hasSuffix("/") { path.removeLast() }
        components.path = "\(path)/xmltv.php"
        components.queryItems = [
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: password)
        ]
        return components.url
    }

    public func buildStreamURL(
        serverURL: URL,
        username: String,
        password: String,
        kind: String,
        streamId: String,
        fileExtension: String
    ) -> URL? {
        guard var components = URLComponents(url: serverURL, resolvingAgainstBaseURL: false) else {
            return nil
        }
        var path = components.path
        if path.hasSuffix("/") { path.removeLast() }
        let safeExt = fileExtension.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        let ext = safeExt.isEmpty ? "ts" : safeExt
        components.path = "\(path)/\(kind)/\(username)/\(password)/\(streamId).\(ext)"
        components.queryItems = nil
        return components.url
    }
}
