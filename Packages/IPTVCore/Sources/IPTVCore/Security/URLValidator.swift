import Foundation

/// Validates user-supplied and provider-supplied URLs to block unsafe schemes and malformed hosts.
public enum URLValidator {
    public static let allowedNetworkSchemes: Set<String> = ["http", "https"]

    public enum ValidationResult: Equatable, Sendable {
        case validHTTPS(URL)
        case validInsecureHTTP(URL)
    }

    /// Validates a network URL string for playlist, EPG, or stream usage.
    /// Rejects non-HTTP(S) schemes (such as `file:`, `javascript:`, `data:`) and missing hosts.
    public static func validateNetworkURL(
        _ rawString: String,
        allowPrivateHosts: Bool = false
    ) -> Result<ValidationResult, AppError> {
        let trimmed = rawString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .failure(.invalidURL("URL cannot be empty."))
        }
        guard let components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased() else {
            return .failure(.invalidURL("Malformed URL syntax."))
        }
        guard allowedNetworkSchemes.contains(scheme) else {
            return .failure(.invalidURL("Unsupported URL scheme '\(scheme)'. Only http and https are allowed."))
        }
        guard let host = components.host?.trimmingCharacters(in: .whitespacesAndNewlines),
              !host.isEmpty else {
            return .failure(.invalidURL("URL must include a valid host."))
        }
        if !allowPrivateHosts && isLoopbackOrLinkLocalHost(host) {
            return .failure(.invalidURL("Loopback and link-local hosts are not permitted."))
        }
        guard let url = components.url else {
            return .failure(.invalidURL("Could not construct a valid URL."))
        }
        if scheme == "https" {
            return .success(.validHTTPS(url))
        } else {
            return .success(.validInsecureHTTP(url))
        }
    }

    /// Checks whether a host is loopback or link-local (basic SSRF safeguard).
    public static func isLoopbackOrLinkLocalHost(_ host: String) -> Bool {
        let normalized = host.lowercased()
            .trimmingCharacters(in: CharacterSet(charactersIn: "[]"))

        if normalized == "localhost" || normalized == "127.0.0.1" || normalized == "::1" || normalized == "0.0.0.0" {
            return true
        }
        if normalized.hasPrefix("127.") || normalized.hasPrefix("169.254.") || normalized.hasPrefix("fe80:") {
            return true
        }
        return false
    }
}
