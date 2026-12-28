//
//  FavoritesManagerView.swift
//  Account
//
//  Created by Claude on 22/07/2026.
//

#if !LOGIC_ONLY
import SwiftUI
import Account
import Models
import CoreUI

/// Sheet for curating favorites: search albums to add, reorder and remove up to
/// four. Edits happen on the view model's working copy; Done hands it to the account, Cancel
/// discards. When the search field is empty the favorites editor is shown;
/// typing switches to tappable search results.
struct FavoritesManagerView: View {

    let viewModel: FavoritesManagerViewModel
    private var model: FavoritesManagerViewModel.State { viewModel.state }

    var body: some View {
        NavigationStack {
            Group {
                if model.query.isEmpty {
                    favoritesEditor
                } else {
                    searchResults
                }
            }
            .navigationTitle(String(localized: .favoritesTitle))
            .toolbarTitleDisplayMode(.inline)
            .searchable(text: Binding(get: { model.query }, set: { viewModel.send(action: .query($0)) }),
                        prompt: String(localized: .favoritesManagerSearchPrompt))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: .accountCancel), systemImage: "xmark") { viewModel.send(action: .cancel) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: .accountDone), systemImage: "checkmark") { viewModel.send(action: .save) }
                        .tint(Color.inkFill)
                }
            }
        }
    }

    // MARK: - Favorites editor (reorder + delete)

    private var favoritesEditor: some View {
        List {
            Section {
                if model.working.isEmpty {
                    Text(.favoritesManagerEmpty(max: AccountViewModel.maxFavorites))
                        .textStyle(.caption)
                } else {
                    ForEach(model.working) { album in
                        #if os(macOS)
                        // macOS has no edit mode, so no delete control: a button per row.
                        HStack(spacing: Spacing.sm) {
                            AlbumRow(album: album.appleMusicAlbumData)
                            Button(String(localized: .favoritesManagerRemove), systemImage: "minus.circle.fill") {
                                model.working.firstIndex(of: album).map { viewModel.send(action: .remove(at: $0)) }
                            }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.plain)
                            .textStyle(.icon, color: .red)
                        }
                        #else
                        AlbumRow(album: album.appleMusicAlbumData)
                        #endif
                    }
                    .onMove { source, destination in
                        source.first.map { viewModel.send(action: .move(from: $0, to: destination)) }
                    }
                    .onDelete { offsets in
                        offsets.reversed().forEach { viewModel.send(action: .remove(at: $0)) }
                    }
                }
            } header: {
                Text(verbatim: "\(model.working.count)/\(AccountViewModel.maxFavorites)")
            }
        }
        // Always-on edit mode surfaces both reorder handles and delete controls —
        // this list exists only to manage favorites, so there's nothing else to tap.
        // macOS has no edit mode: rows drag to reorder there, and a button removes one.
        #if os(iOS)
        .environment(\.editMode, .constant(.active))
        #endif
    }

    // MARK: - Search results (tap to add)

    private var searchResults: some View {
        List {
            ForEach(model.results) { data in
                Button {
                    viewModel.send(action: .add(id: data.id))
                } label: {
                    HStack(spacing: Spacing.sm) {
                        AlbumRow(album: data)
                        addIndicator(for: data)
                    }
                }
                .buttonStyle(.plain)
                .disabled(model.contains(data.id) || !model.canAddMore)
            }
        }
        .overlay { if model.isSearching && model.results.isEmpty { ProgressView() } }
    }

    @ViewBuilder
    private func addIndicator(for data: AppleMusicAlbumData) -> some View {
        if model.contains(data.id) {
            Image(systemName: "checkmark.circle.fill")
                .textStyle(.icon, color: Color.ink)
        } else if model.canAddMore {
            Image(systemName: "plus.circle")
                .textStyle(.icon, color: Color.ink)
        } else {
            Image(systemName: "plus.circle")
                .textStyle(.icon, color: .tertiary)
        }
    }
}

#endif
