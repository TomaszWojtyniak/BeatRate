//
//  FavoritesSectionView.swift
//  Account
//
//  Created by Claude on 22/07/2026.
//

#if !LOGIC_ONLY
import Account
import CoreUI
import Models
import SwiftUI

/// The favorites as a shelf, with a "+" at its end until all four are picked, and a button
/// to share them once they are.
struct FavoritesSectionView: View {
    let albums: [AlbumModel]
    let canShare: Bool
    let onSelect: (AlbumModel) -> Void
    let onManage: () -> Void
    let onShare: () -> Void

    private var title: String { String(localized: .favoritesTitle) }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack {
                Text(title)
                    .textStyle(.section)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Spacing.xs)
                if canShare {
                    Button(String(localized: .favoritesShare), action: onShare)
                        .sideButton()
                        .accessibilityLabel(String(localized: .favoritesShareAccessibility))
                }
            }
            HomeSectionView(name: title, showsTitle: false, albums: albums, onSelect: onSelect) {
                if albums.count < AccountViewModel.maxFavorites { addSlot }
            }
        }
    }

    private var addSlot: some View {
        Button(action: onManage) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                RoundedRectangle(cornerRadius: Radius.medium)
                    .fill(.quaternary)
                    .aspectRatio(1, contentMode: .fit)
                    .overlay { Image(systemName: "plus").textStyle(.icon, color: Color.ink) }
                Text(.favoritesAdd)
                    .textStyle(.itemTitle)
                    .multilineTextAlignment(.leading)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
#endif
