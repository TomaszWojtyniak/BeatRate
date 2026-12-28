//
//  EditProfileView.swift
//  Account
//
//  Created by Tomasz Wojtyniak on 09/01/2026.
//

#if !LOGIC_ONLY
import SwiftUI
import Account
import Models
import CoreUI

struct EditProfileView: View {
    let viewModel: EditProfileViewModel
    let favoritesCount: Int
    /// False until the account has loaded its favorites.
    let canEditFavorites: Bool
    /// The size class of the window that presents the sheet: a half-height card over
    /// an iPhone, a form sheet over an iPad.
    let overRegularWidth: Bool
    @Environment(\.presenter) private var presenter
    /// Typed here and sent on Save (decision 4B).
    @State private var firstName: String
    @State private var lastName: String
    @FocusState private var focusedField: Field?

    private enum Field { case first, last }

    init(viewModel: EditProfileViewModel, favoritesCount: Int, canEditFavorites: Bool,
         overRegularWidth: Bool = false) {
        self.viewModel = viewModel
        self.favoritesCount = favoritesCount
        self.canEditFavorites = canEditFavorites
        self.overRegularWidth = overRegularWidth
        _firstName = State(initialValue: viewModel.state.firstName)
        _lastName = State(initialValue: viewModel.state.lastName)
    }

    private var isSaving: Bool { viewModel.state.isSaving }

    private var canSave: Bool { viewModel.state.canSave(firstName: firstName, lastName: lastName) }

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
                        viewModel.send(action: .editFavorites)
                    } label: {
                        HStack(spacing: Spacing.xs) {
                            LabeledContent(String(localized: .editProfileEditFavorites),
                                           value: "\(favoritesCount)/\(AccountViewModel.maxFavorites)")
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "chevron.right")
                                .textStyle(.captionEmphasis, color: .tertiary)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .disabled(isSaving || !canEditFavorites)
                }
            }
            .formStyle(.grouped)
            .navigationTitle(String(localized: .editProfileTitle))
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: .accountCancel), systemImage: "xmark") { viewModel.send(action: .cancel) }
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: .editProfileSave), systemImage: "checkmark") { save() }
                        .tint(Color.inkFill)
                        .disabled(!canSave)
                }
            }
            .disabled(isSaving)
        }
        .adaptiveSheet([.medium, .large], overRegularWidth: overRegularWidth)
        .presentationDragIndicator(.visible)
        .sheet(isPresented: presenter.binding(.favoritesManager, over: .editProfile)) {
            if let manager = presenter.model(.favoritesManager) as? FavoritesManagerViewModel {
                FavoritesManagerView(viewModel: manager)
                    .sheetSizing()
            }
        }
    }

    private func save() {
        viewModel.send(action: .save(firstName: firstName, lastName: lastName))
    }
}
#endif
