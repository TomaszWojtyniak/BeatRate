import Foundation
import Models
import Synchronization
import Testing
@testable import SwiftDataManager

@MainActor
struct HistoryCacheTests {

    @Test func `history reads back for the same player and user only`() async throws {
        let manager = try ManagerUnderTest().manager
        try await manager.cacheHistory(["b", "a"].map { Fixture.appleMusicAlbum($0) }, player: .spotify, userId: "u")

        #expect(try await manager.getCachedHistory(player: .spotify, userId: "u")?.map(\.id) == ["b", "a"])
        #expect(try await manager.getCachedHistory(player: .appleMusic, userId: "u") == nil)
        #expect(try await manager.getCachedHistory(player: .spotify, userId: nil) == nil)
    }

    @Test func `newer history replaces the older one`() async throws {
        let sut = try ManagerUnderTest()
        try await sut.manager.cacheHistory([Fixture.appleMusicAlbum("old")], player: .spotify, userId: nil)

        try await sut.manager.cacheHistory([Fixture.appleMusicAlbum("new")], player: .appleMusic, userId: nil)

        #expect(try sut.count(CachedHistory.self) == 1)
        #expect(try await sut.manager.getCachedHistory(player: .appleMusic, userId: nil)?.map(\.id) == ["new"])
    }

    @Test func `history is kept for a day`() async throws {
        let time = Mutex(Date(timeIntervalSince1970: 0))
        let manager = SwiftDataManager.inMemory(now: { time.withLock { $0 } })
        try await manager.cacheHistory([Fixture.appleMusicAlbum("a")], player: .spotify, userId: nil)

        time.withLock { $0 = Date(timeIntervalSince1970: 86_399) }
        #expect(try await manager.getCachedHistory(player: .spotify, userId: nil) != nil)
        time.withLock { $0 = Date(timeIntervalSince1970: 86_400) }
        #expect(try await manager.getCachedHistory(player: .spotify, userId: nil) == nil)
    }

    @Test func `history that will not encode leaves the cache as it was`() async throws {
        let manager = try ManagerUnderTest().manager
        try await manager.cacheHistory([Fixture.appleMusicAlbum("a")], player: .spotify, userId: nil)

        await #expect(throws: EncodingError.self) {
            try await manager.cacheHistory([Fixture.unencodableAlbum], player: .spotify, userId: nil)
        }

        #expect(try await manager.getCachedHistory(player: .spotify, userId: nil)?.map(\.id) == ["a"])
    }
}
