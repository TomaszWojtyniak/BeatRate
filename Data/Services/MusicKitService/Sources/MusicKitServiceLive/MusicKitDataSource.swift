//
//  MusicKitDataSource.swift
//  MusicKitServiceLive
//

#if !LOGIC_ONLY
import Foundation
import MusicKit
import MusicKitService

/// `AppleMusicDataSource` on MusicKit's `MusicDataRequest`.
nonisolated struct MusicKitDataSource: AppleMusicDataSource {
    func data(for request: URLRequest) async throws -> Data {
        do {
            return try await MusicDataRequest(urlRequest: request).response().data
        } catch let error as MusicDataRequest.Error where error.status == 404 {
            throw AppleMusicNotFoundError()
        } catch let error as MusicDataRequest.Error where error.status == 429 {
            throw AppleMusicThrottledError()
        }
    }

    func countryCode() async throws -> String {
        try await MusicDataRequest.currentCountryCode
    }
}
#endif
