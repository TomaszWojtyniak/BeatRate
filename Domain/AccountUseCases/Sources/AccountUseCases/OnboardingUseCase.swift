//
//  OnboardingUseCase.swift
//  AccountUseCases
//

import AccountRepository
import CoreApp
import HomeRepository
import Models

/// The albums a new user can rate before they have an account, and where those ratings wait.
public protocol OnboardingUseCaseProtocol: Sendable {
    func recentlyListened(on player: MusicPlayer) async throws -> [AlbumModel]
    /// Albums most people know, for a user without a listening history. The ones the
    /// catalog does not have in this country are left out.
    func knownAlbums() async -> [AlbumModel]
    /// The album with the listeners' average, or nil if it could not be loaded.
    func ratedByListeners(albumId: String) async -> AlbumModel?
    /// Keeps the ratings on the device until the user signs in.
    func saveRatings(_ ratings: [GuestRating]) async
}

public actor OnboardingUseCase: OnboardingUseCaseProtocol {
    /// Apple throttles bursts of catalog requests.
    private nonisolated static let maxConcurrentAlbumFetches = 5

    private let accountRepository: AccountRepositoryProtocol
    private let homeRepository: HomeRepositoryProtocol
    private let userDefaults: UserDefaultsManager
    private let knownAlbumIds: [String]

    public init(accountRepository: AccountRepositoryProtocol, homeRepository: HomeRepositoryProtocol,
                userDefaults: UserDefaultsManager, knownAlbumIds: [String]) {
        self.accountRepository = accountRepository
        self.homeRepository = homeRepository
        self.userDefaults = userDefaults
        self.knownAlbumIds = knownAlbumIds
    }

    public func recentlyListened(on player: MusicPlayer) async throws -> [AlbumModel] {
        try await accountRepository.getRecentlyListenedAlbums(for: player)
    }

    public func knownAlbums() async -> [AlbumModel] {
        await knownAlbumIds.concurrentCompactMap(maxConcurrent: Self.maxConcurrentAlbumFetches) { await self.album($0) }
    }

    public func ratedByListeners(albumId: String) async -> AlbumModel? {
        await album(albumId)
    }

    public func saveRatings(_ ratings: [GuestRating]) async {
        userDefaults.guestRatings = ratings
    }

    private func album(_ id: String) async -> AlbumModel? {
        if let cached = try? await homeRepository.getCachedAlbum(albumId: id) { return cached }
        return try? await homeRepository.fetchAndCacheAlbum(albumId: id)
    }
}
