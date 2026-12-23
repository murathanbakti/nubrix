import AppKit
import Foundation

/// One app with media in Now Playing, as listed by `nubrix-media-sources.pl stream`.
struct MediaSource: Identifiable, Equatable, Decodable {
    let id: String
    /// The Now Playing client, which can be a helper such as `com.apple.WebKit.GPU`.
    let bundleIdentifier: String
    /// The app to show and activate: the client's parent app when the client is a helper.
    let appBundleIdentifier: String
    let appName: String
    let pid: pid_t?
    let title: String
    let artist: String
    let album: String
    let isPlaying: Bool
    let duration: Double?
    let elapsedTime: Double?
    let timestamp: Double?
    let playbackRate: Double?
    let isNowPlaying: Bool
    let artworkData: Data?
    let artwork: NSImage?

    private enum CodingKeys: String, CodingKey {
        case id, bundleIdentifier, appBundleIdentifier, appName, pid, title, artist, album, isPlaying
        case duration, elapsedTime, timestamp, playbackRate, artworkData, isNowPlaying
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        bundleIdentifier = try c.decodeIfPresent(String.self, forKey: .bundleIdentifier) ?? ""
        let app = try c.decodeIfPresent(String.self, forKey: .appBundleIdentifier) ?? ""
        appBundleIdentifier = app.isEmpty ? bundleIdentifier : app
        appName = try c.decodeIfPresent(String.self, forKey: .appName) ?? ""
        pid = try c.decodeIfPresent(pid_t.self, forKey: .pid)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        artist = try c.decodeIfPresent(String.self, forKey: .artist) ?? ""
        album = try c.decodeIfPresent(String.self, forKey: .album) ?? ""
        isPlaying = try c.decodeIfPresent(Bool.self, forKey: .isPlaying) ?? false
        duration = try c.decodeIfPresent(Double.self, forKey: .duration)
        elapsedTime = try c.decodeIfPresent(Double.self, forKey: .elapsedTime)
        timestamp = try c.decodeIfPresent(Double.self, forKey: .timestamp)
        playbackRate = try c.decodeIfPresent(Double.self, forKey: .playbackRate)
        isNowPlaying = try c.decodeIfPresent(Bool.self, forKey: .isNowPlaying) ?? false
        artworkData = try c.decodeIfPresent(String.self, forKey: .artworkData)
            .flatMap { Data(base64Encoded: $0, options: .ignoreUnknownCharacters) }
        artwork = artworkData.flatMap(NSImage.init(data:))
    }

    /// `title · artist`, or just the title when there is no artist.
    var line: String {
        artist.isEmpty ? title : "\(title) · \(artist)"
    }

    static func == (lhs: MediaSource, rhs: MediaSource) -> Bool {
        lhs.id == rhs.id
            && lhs.bundleIdentifier == rhs.bundleIdentifier
            && lhs.appBundleIdentifier == rhs.appBundleIdentifier
            && lhs.appName == rhs.appName
            && lhs.pid == rhs.pid
            && lhs.title == rhs.title
            && lhs.artist == rhs.artist
            && lhs.album == rhs.album
            && lhs.isPlaying == rhs.isPlaying
            && lhs.duration == rhs.duration
            && lhs.elapsedTime == rhs.elapsedTime
            && lhs.timestamp == rhs.timestamp
            && lhs.playbackRate == rhs.playbackRate
            && lhs.isNowPlaying == rhs.isNowPlaying
            && lhs.artworkData == rhs.artworkData
    }
}

/// One line of `nubrix-media-sources.pl stream`: always the full list.
struct MediaSourcesSnapshot: Decodable {
    let sources: [MediaSource]
}

/// A control on a source row, with the AppleScript command Music, Spotify and Kaset all use for it.
enum MediaSourceAction: String {
    case playPause = "playpause"
    case nextTrack = "next track"
    case previousTrack = "previous track"
}
