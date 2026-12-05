//
//  EditProfileViewModel.swift
//  Account
//

import Models
import Observation

/// The edit-profile sheet. The names are typed in the view and sent on Save (decision 4B);
/// the sheet stays, disabled, until the account has stored them.
@Observable
public final class EditProfileViewModel: ViewModel {
    public struct State: Encodable, Equatable {
        /// The names the fields start from.
        public let firstName: String
        public let lastName: String
        public var isSaving = false

        public func canSave(firstName: String, lastName: String) -> Bool {
            !isSaving && !(firstName.isEmpty && lastName.isEmpty)
        }
    }

    public enum Action {
        case save(firstName: String, lastName: String)
        case editFavorites
        case cancel
    }

    enum Message {
        case viewAction(Action)
        case saved
    }

    public internal(set) var state: State
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?

    private let save: (String, String) async -> Void
    private let editFavorites: () -> Void
    private let close: () -> Void

    public init(profile: FirebaseUserProfile?, save: @escaping (String, String) async -> Void,
                editFavorites: @escaping () -> Void, close: @escaping () -> Void) {
        state = State(firstName: profile?.firstName ?? "", lastName: profile?.lastName ?? "")
        self.save = save
        self.editFavorites = editFavorites
        self.close = close
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    func update(state: inout State, message: Message) {
        switch message {
        case .viewAction(.save(let firstName, let lastName)):
            guard state.canSave(firstName: firstName, lastName: lastName) else { return }
            state.isSaving = true
            pending = Task { [save, close] in
                await save(firstName, lastName)
                send(message: .saved)
                close()
            }
        case .saved:
            state.isSaving = false
        case .viewAction(.editFavorites) where !state.isSaving:
            pending = Task { [editFavorites] in editFavorites() }
        case .viewAction(.cancel) where !state.isSaving:
            pending = Task { [close] in close() }
        case .viewAction(.editFavorites), .viewAction(.cancel):
            break
        }
    }
}
