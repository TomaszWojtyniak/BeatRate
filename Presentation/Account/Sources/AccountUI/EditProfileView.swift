//
//  EditProfileView.swift
//  Account
//
//  Created by Tomasz Wojtyniak on 09/01/2026.
//

#if os(iOS)
import SwiftUI
import Account
import Models
import CoreUI

struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var firstName: String
    @State private var lastName: String
    @State private var favorites: [AlbumModel]
    @Environment(\.presenter) private var presenter
    @State private var isSaving = false
    @FocusState private var focusedField: Field?

    private enum Field { case first, last }

    let currentFirstName: String?
    let currentLastName: String?
    let onSave: (String, String) async -> Void
    let onSaveFavorites: ([AlbumModel]) async -> Void
    let onEditFavorites: () -> Void

    init(firstName: String?,
         lastName: String?,
         favorites: [AlbumModel],
         onSave: @escaping (String, String) async -> Void,
         onSaveFavorites: @escaping ([AlbumModel]) async -> Void,
         onEditFavorites: @escaping () -> Void) {
        self.currentFirstName = firstName
        self.currentLastName = lastName
        self._firstName = State(initialValue: firstName ?? "")
        self._lastName = State(initialValue: lastName ?? "")
        self._favorites = State(initialValue: favorites)
        self.onSave = onSave
        self.onSaveFavorites = onSaveFavorites
        self.onEditFavorites = onEditFavorites
    }

    private var canSave: Bool {
        AccountViewModel.canSaveProfile(firstName: firstName, lastName: lastName, isSaving: isSaving)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(String(localized: .editProfileSectionName)) {
                    TextField(String(localized: .editProfileFirstName), text: $firstName)
                        .textContentType(.givenName)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .focused($focusedField, equals: .first)
                        .onSubmit { focusedField = .last }

                    TextField(String(localized: .editProfileLastName), text: $lastName)
                        .textContentType(.familyName)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($focusedField, equals: .last)
                        .onSubmit { if canSave { save() } }
                }

                Section(String(localized: .favoritesTitle)) {
                    Button {
                        // The view model logs the tap and opens the manager over this sheet.
                        onEditFavorites()
                    } label: {
                        HStack {
                            Text(.editProfileEditFavorites)
                                .foregroundStyle(.primary)
                            
                            Spacer()
                            
                            Text(verbatim: "\(favorites.count)/\(AccountViewModel.maxFavorites)")
                                .foregroundStyle(.primary)
                            
                            Image(systemName: "chevron.right")
                                .textStyle(.iconRowAccessory, foreground: .tertiary)
                        }
                    }
                    .disabled(isSaving)
                }
            }
            .navigationTitle(String(localized: .editProfileTitle))
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: .accountCancel)) { dismiss() }
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: .editProfileSave)) { save() }
                        .disabled(!canSave)
                }
            }
            .disabled(isSaving)
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: presenter.binding(.favoritesManager, over: .editProfile)) {
            FavoritesManagerView(initial: favorites) { updated in
                favorites = updated
                await onSaveFavorites(updated)
            }
        }
    }

    private func save() {
        Task {
            isSaving = true
            await onSave(firstName, lastName)
            isSaving = false
            dismiss()
        }
    }
}
#endif
