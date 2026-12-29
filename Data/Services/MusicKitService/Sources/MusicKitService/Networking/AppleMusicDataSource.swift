//
//  AppleMusicDataSource.swift
//  MusicKitService
//

import Foundation

/// The two raw Apple Music API calls the catalog is built on, behind a seam so it builds
/// and tests without MusicKit.
nonisolated public protocol AppleMusicDataSource: Sendable {
    /// Throws `AppleMusicNotFoundError` when the catalog does not have what was asked for,
    /// `AppleMusicThrottledError` when Apple refuses because there were too many requests.
    func data(for request: URLRequest) async throws -> Data
    /// The country of the user's own account.
    func countryCode() async throws -> String
}

nonisolated public struct AppleMusicNotFoundError: Error {
    public init() {}
}

nonisolated public struct AppleMusicThrottledError: Error {
    public init() {}
}
