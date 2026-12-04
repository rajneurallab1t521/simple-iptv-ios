import Foundation

/// Decodes JSON values that providers inconsistently send as either String, Int, Double, or Bool.
public struct FlexibleString: Decodable, Sendable, Equatable {
    public let value: String

    public init(_ value: String) {
        self.value = value
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let str = try? container.decode(String.self) {
            value = str
        } else if let intVal = try? container.decode(Int.self) {
            value = String(intVal)
        } else if let doubleVal = try? container.decode(Double.self) {
            value = String(doubleVal)
        } else if let boolVal = try? container.decode(Bool.self) {
            value = boolVal ? "1" : "0"
        } else {
            value = ""
        }
    }
}

public struct FlexibleInt: Decodable, Sendable, Equatable {
    public let value: Int?

    public init(_ value: Int?) {
        self.value = value
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            value = intVal
        } else if let str = try? container.decode(String.self) {
            value = Int(str.trimmingCharacters(in: .whitespacesAndNewlines))
        } else if let doubleVal = try? container.decode(Double.self) {
            value = Int(doubleVal)
        } else {
            value = nil
        }
    }
}

public struct XtreamAuthResponse: Decodable, Sendable {
    public struct UserInfo: Decodable, Sendable {
        public let username: String?
        public let status: String?
        public let auth: FlexibleInt?
        public let expDate: FlexibleString?

        enum CodingKeys: String, CodingKey {
            case username, status, auth
            case expDate = "exp_date"
        }
    }

    public struct ServerInfo: Decodable, Sendable {
        public let url: String?
        public let port: FlexibleString?
        public let httpsPort: FlexibleString?
        public let serverProtocol: String?

        enum CodingKeys: String, CodingKey {
            case url, port
            case httpsPort = "https_port"
            case serverProtocol = "server_protocol"
        }
    }

    public let userInfo: UserInfo?
    public let serverInfo: ServerInfo?

    enum CodingKeys: String, CodingKey {
        case userInfo = "user_info"
        case serverInfo = "server_info"
    }
}

public struct XtreamCategoryDTO: Decodable, Sendable {
    public let categoryId: FlexibleString?
    public let categoryName: String?

    enum CodingKeys: String, CodingKey {
        case categoryId = "category_id"
        case categoryName = "category_name"
    }
}

public struct XtreamLiveStreamDTO: Decodable, Sendable {
    public let num: FlexibleInt?
    public let name: String?
    public let streamId: FlexibleInt?
    public let streamIcon: String?
    public let epgChannelId: String?
    public let categoryId: FlexibleString?
    public let added: FlexibleString?

    enum CodingKeys: String, CodingKey {
        case num, name, added
        case streamId = "stream_id"
        case streamIcon = "stream_icon"
        case epgChannelId = "epg_channel_id"
        case categoryId = "category_id"
    }
}

public struct XtreamVODStreamDTO: Decodable, Sendable {
    public let name: String?
    public let streamId: FlexibleInt?
    public let streamIcon: String?
    public let categoryId: FlexibleString?
    public let containerExtension: String?
    public let plot: String?
    public let genre: String?
    public let releaseDate: String?
    public let added: FlexibleString?

    enum CodingKeys: String, CodingKey {
        case name, plot, genre, added
        case streamId = "stream_id"
        case streamIcon = "stream_icon"
        case categoryId = "category_id"
        case containerExtension = "container_extension"
        case releaseDate = "releaseDate"
    }
}

public struct XtreamSeriesDTO: Decodable, Sendable {
    public let seriesId: FlexibleInt?
    public let name: String?
    public let cover: String?
    public let plot: String?
    public let genre: String?
    public let releaseDate: String?
    public let categoryId: FlexibleString?
    public let lastModified: FlexibleString?

    enum CodingKeys: String, CodingKey {
        case name, cover, plot, genre
        case seriesId = "series_id"
        case releaseDate = "releaseDate"
        case categoryId = "category_id"
        case lastModified = "last_modified"
    }
}

public struct XtreamEpisodeDTO: Decodable, Sendable {
    public let id: FlexibleString?
    public let episodeNum: FlexibleInt?
    public let title: String?
    public let containerExtension: String?
    public let season: FlexibleInt?

    enum CodingKeys: String, CodingKey {
        case id, title, season
        case episodeNum = "episode_num"
        case containerExtension = "container_extension"
    }
}

public struct XtreamSeriesInfoResponse: Decodable, Sendable {
    public let episodesBySeason: [String: [XtreamEpisodeDTO]]

    enum CodingKeys: String, CodingKey {
        case episodes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let dict = try? container.decode([String: [XtreamEpisodeDTO]].self, forKey: .episodes) {
            self.episodesBySeason = dict
        } else if let array = try? container.decode([[XtreamEpisodeDTO]].self, forKey: .episodes) {
            var mapped: [String: [XtreamEpisodeDTO]] = [:]
            for (idx, list) in array.enumerated() {
                mapped[String(idx + 1)] = list
            }
            self.episodesBySeason = mapped
        } else {
            self.episodesBySeason = [:]
        }
    }
}
