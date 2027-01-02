//
//  GetHomeShelvesUseCase.swift
//  AccountUseCases
//

import AccountRepository
import Models

public protocol GetHomeShelvesUseCaseProtocol: Sendable {
    /// What the user listened to and has not rated. Nil: not loaded. The listening history is
    /// cached; `refresh` loads it anew.
    func fetchUnrated(for player: MusicPlayer?, refresh: Bool) async -> [AlbumModel]?
}

public actor GetHomeShelvesUseCase: GetHomeShelvesUseCaseProtocol {
    /// As many albums as a shelf shows.
    static let limit = 10

    private let accountRepository: AccountRepositoryProtocol

    public init(accountRepository: AccountRepositoryProtocol) {
        self.accountRepository = accountRepository
    }

    public func fetchUnrated(for player: MusicPlayer?, refresh: Bool) async -> [AlbumModel]? {
        await accountRepository.getUnratedAlbums(for: player, limit: Self.limit, refresh: refresh)
    }
}
