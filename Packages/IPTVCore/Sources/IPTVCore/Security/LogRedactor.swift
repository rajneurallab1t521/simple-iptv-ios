import Foundation

/// Redacts credentials, userinfo, and sensitive query parameters before logging or displaying diagnostics.
public enum LogRedactor {
    private static let sensitiveQueryKeys: Set<String> = [
        "password", "pass", "pwd", "token", "auth", "key",
        "apikey", "api_key", "secret", "access_token", "session", "username", "user"
    ]

    /// Returns a redacted representation of a URL, masking userinfo and sensitive query values.
    public static func redact(url: URL) -> String {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return "<redacted-invalid-url>"
        }
        if components.user != nil || components.password != nil {
            components.user = "REDACTED"
            components.password = "REDACTED"
        }
        if let queryItems = components.queryItems, !queryItems.isEmpty {
            components.queryItems = queryItems.map { item in
                if sensitiveQueryKeys.contains(item.name.lowercased()) {
                    return URLQueryItem(name: item.name, value: "REDACTED")
                }
                return item
            }
        }
        return components.string ?? "<redacted-url>"
    }

    /// Redacts any URL-like substrings containing credentials or sensitive query keys from arbitrary text.
    public static func redact(message: String) -> String {
        guard !message.isEmpty else { return message }
        let pattern = #"https?://[^\s"'<>]+"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return message
        }
        let nsString = message as NSString
        let matches = regex.matches(in: message, range: NSRange(location: 0, length: nsString.length))
        var result = message
        for match in matches.reversed() {
            let matchedString = nsString.substring(with: match.range)
            if let url = URL(string: matchedString) {
                let redacted = redact(url: url)
                if let range = Range(match.range, in: result) {
                    result.replaceSubrange(range, with: redacted)
                }
            }
        }
        return result
    }
}
