//
//  GetHomeShelvesUseCase.swift
//  AccountUseCases
//

import AccountRepository
import Models

public protocol GetHomeShelvesUseCaseProtocol: Sendable {
    /// What the user listened to and has not rated, and what they rated last. Nil: not loaded.
    func fetchShelves(for player: MusicPlayer?) async -> (unrated: [AlbumModel]?, rated: [AlbumModel]?)
}

public actor GetHomeShelvesUseCase: GetHomeShelvesUseCaseProtocol {
    /// As many albums as a shelf shows.
    static let limit = 10

    private let accountRepository: AccountRepositoryProtocol

    public init(accountRepository: AccountRepositoryProtocol) {
        self.accountRepository = accountRepository
    }

    public func fetchShelves(for player: MusicPlayer?) async -> (unrated: [AlbumModel]?, rated: [AlbumModel]?) {
        await accountRepository.getHomeShelves(for: player, limit: Self.limit)
    }
}
