//
//  GetAppUseCase.swift
//  AppUseCases
//
//  Created by Tomasz Wojtyniak on 16/09/2025.
//

import Foundation
import SwiftDataManager
import SwiftData
import Models
import MusicRepository

public protocol GetAppUseCaseProtocol: Sendable {
    func getCurrentUser() async throws -> User?
    func isUserLoggedIn() async -> Bool
    func observeLoginState() -> AsyncStream<Bool>
    /// Whether Apple Music access is granted; Home and Search need it, Account does not.
    func hasMusicAccess() async -> Bool
}

public actor GetAppUseCase: GetAppUseCaseProtocol {
    let swiftDataManager: SwiftDataManagerProtocol
    let musicRepository: MusicRepositoryProtocol

    public init(swiftDataManager: SwiftDataManagerProtocol, musicRepository: MusicRepositoryProtocol) {
        self.swiftDataManager = swiftDataManager
        self.musicRepository = musicRepository
    }

    public func hasMusicAccess() async -> Bool {
        await musicRepository.isAppleMusicAuthorized()
    }

    @MainActor
    public func getCurrentUser() async throws -> User? {
        try await self.swiftDataManager.getCurrentUser()
    }

    @MainActor
    public func isUserLoggedIn() async -> Bool {
        await self.swiftDataManager.isUserLoggedIn()
    }

    @MainActor
    public func observeLoginState() -> AsyncStream<Bool> {
        self.swiftDataManager.observeLoginState()
    }
}
