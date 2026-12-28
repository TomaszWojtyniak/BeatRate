//
//  AccountView.swift
//  Account
//
//  Created by Tomasz Wojtyniak on 30/06/2025.
//

#if !LOGIC_ONLY
import SwiftUI
import Settings
import SettingsUI
import Models
import CoreUI
import CoreApp
import Account
import Observation

public struct AccountView: View {

    let viewModel: AccountViewModel
    /// Sheets are Core state: the view model opens them, this screen draws what is in them.
    @Environment(\.presenter) private var presenter

    public init(viewModel: AccountViewModel) {
        self.viewModel = viewModel
    }

    private var state: AccountViewModel.State { viewModel.state }

    @Environment(\.isRegularWidth) private var isRegularWidth
    @State private var position = ScrollPosition()

    public var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.xl) {
                profile
                if state.hasLoaded {
                    FavoritesSectionView(
                        albums: state.favorites,
                        canShare: state.canShareFavorites,
                        onSelect: { viewModel.send(action: .openAlbum(id: $0.id, section: .favorites)) },
                        onManage: { viewModel.send(action: .manageFavorites(source: "empty_slot")) },
                        onShare: { viewModel.send(action: .shareFavorites) }
                    )
                }
                if !state.recentlyListened.isEmpty {
                    HomeSectionView(
                        name: String(localized: AccountSection.Kind.recentlyListened.title),
                        albums: state.recentlyListened,
                        onSelect: { viewModel.send(action: .openAlbum(id: $0.id, section: .recentlyListened)) },
                        onSeeAll: { viewModel.send(action: .seeAll(.recentlyListened)) }
                    )
                }
                if !state.rated.isEmpty { ratings }
            }
            .scenePadding(.horizontal)
            .pageTop()
            .padding(.bottom, Spacing.lg)
            .opacity(state.phase == .loading ? 0 : 1)
            // Suppress only the implicit fade tied to loading; leave
            // sheet/navigation transitions alone.
            .animation(nil, value: state.phase)
        }
        .overlay { if state.phase == .loading { ProgressView() } }
        // Pull to refresh needs the page to bounce even when it fits the screen;
        // everywhere else content that fits stays put.
        .scrollBounceBehavior(.always, axes: .vertical)
        .refreshable {
            viewModel.send(action: .refresh)
            // `.refreshable` wants to await: wait for Core, so the spinner stays until the account is back.
            for await refreshing in Observations({ viewModel.state.isRefreshing }) where !refreshing { break }
            // A shelf that came with the refresh leaves the page pulled down: bring it back
            // once the spinner is gone.
            Task {
                try? await Task.sleep(for: .seconds(0.4))
                withAnimation(AppAnimation.standard) { position.scrollTo(edge: .top) }
            }
        }
        .scrollPosition($position)
        .navigationTitle(String(localized: .accountNavigationTitle))
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar {
            SettingsToolbarItem { viewModel.send(action: .openSettings) }
        }
        .sheet(isPresented: presenter.binding(.settings)) {
            if let settings = presenter.model(.settings) as? SettingsViewModel {
                SettingsView(viewModel: settings, overRegularWidth: isRegularWidth)
            }
        }
        .sheet(isPresented: presenter.binding(.favoritesManager)) {
            if let manager = presenter.model(.favoritesManager) as? FavoritesManagerViewModel {
                FavoritesManagerView(viewModel: manager)
                    .sheetSizing()
            }
        }
        .fullScreenCover(isPresented: presenter.binding(.favoritesShare)) {
            if let share = presenter.model(.favoritesShare) as? FavoritesShareViewModel {
                FavoritesShareView(viewModel: share)
                    .sheetSizing()
            }
        }
        .sheet(isPresented: presenter.binding(.editProfile)) {
            if let edit = presenter.model(.editProfile) as? EditProfileViewModel {
                // The count follows the account: favorites saved from the manager on top show at once.
                EditProfileView(viewModel: edit, favoritesCount: state.favorites.count,
                                canEditFavorites: state.hasLoaded, overRegularWidth: isRegularWidth)
                    .environment(\.presenter, presenter)
            }
        }
    }

    // MARK: - Profile

    private var profile: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(spacing: Spacing.md) {
                Text(AccountViewModel.initials(of: state.profile))
                    .textStyle(.value, color: .white)
                    .frame(width: Size.avatar, height: Size.avatar)
                    .background(Color.inkFill, in: .circle)
                    // The circle doesn't grow, so the letters stop while they still fit it.
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(AccountViewModel.displayName(of: state.profile)).textStyle(.headline)
                    if let email = state.profile?.email, AccountViewModel.fullName(of: state.profile) != nil {
                        Text(email).textStyle(.detail)
                    }
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.xl) { stats; Spacer(minLength: 0); editProfile }
                VStack(alignment: .leading, spacing: Spacing.md) { stats; editProfile }
            }
        }
    }

    @ViewBuilder private var stats: some View {
        stat("\(state.rated.count)", label: .accountStatRated)
        stat(state.averageRating?.score ?? "—", label: .accountStatAverage)
    }

    private func stat(_ value: String, label: LocalizedStringResource) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).textStyle(.stat)
            Text(label).textStyle(.caption)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }

    private var editProfile: some View {
        Button(String(localized: .accountEditProfile)) { viewModel.send(action: .editProfile) }
            .sideButton()
            .fixedSize()
    }

    // MARK: - Ratings

    /// The first rated albums with their scores, in as many columns as fit; the title leads to all of them.
    private var ratings: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            SectionTitle(name: String(localized: AccountSection.Kind.ratings.title), count: state.rated.count) {
                viewModel.send(action: .seeAll(.ratings))
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Size.listColumn), spacing: Spacing.xl)], spacing: Spacing.xs) {
                ForEach(state.rated.prefix(SectionTitle.seeAllThreshold)) { album in
                    VStack(spacing: Spacing.xs) {
                        Divider()
                        Button {
                            viewModel.send(action: .openAlbum(id: album.id, section: .ratings))
                        } label: {
                            AlbumRow(album: album.appleMusicAlbumData, rating: album.userRating)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

extension AccountSection.Kind {
    /// The section's name on screen and on its grid.
    public var title: LocalizedStringResource {
        switch self {
        case .favorites: .favoritesTitle
        case .recentlyListened: .accountSectionRecentlyListened
        case .ratings: .accountSectionRatings
        }
    }
}
#endif
