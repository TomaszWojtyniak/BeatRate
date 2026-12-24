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
    @State private var isWide = false

    /// Profile and favorites side by side only with room for both: a regular width
    /// that is also wider than tall (iPhone Duo opened wide). A compact width, in
    /// landscape too, keeps them in one readable column.
    private var cardsSideBySide: Bool { isWide && isRegularWidth }

    private var topCardsLayout: AnyLayout {
        cardsSideBySide ? AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.md))
                        : AnyLayout(VStackLayout(spacing: Spacing.md))
    }

    private var displayName: String { AccountViewModel.displayName(of: state.profile) }

    private var initials: String { AccountViewModel.initials(of: state.profile) }

    public var body: some View {
        ZStack {
            ScrollView {
                GlassEffectContainer(spacing: Spacing.md) {
                    LazyVStack(spacing: Spacing.md) {
                        // Profile and favorites side by side in a wide, regular window;
                        // otherwise a readable column. The shelves below run full width.
                        topCardsLayout {
                            profileCard

                            if state.hasLoaded {
                                FavoritesSectionView(
                                    albums: state.favorites,
                                    canShare: state.canShareFavorites,
                                    selectedAlbum: Binding(get: { nil }, set: { album in
                                        album.map { viewModel.send(action: .openAlbum(id: $0.id, section: .favorites)) }
                                    }),
                                    onManage: { viewModel.send(action: .manageFavorites(source: "empty_slot")) },
                                    onShare: { viewModel.send(action: .shareFavorites) }
                                )
                                .padding(Spacing.lg)
                                .roundedMaterialBackground()
                            }
                        }
                        .padding(.horizontal, Spacing.md)
                        .padding(.top, Spacing.xs)
                        .readableContentWidth(cardsSideBySide ? nil : Size.readableContent)

                        if !state.recentlyListened.isEmpty {
                            section(.recentlyListened)
                                .sectionChrome()
                        }

                        if !state.rated.isEmpty {
                            section(.ratings)
                                .sectionChrome()
                        }
                    }
                    .padding(.bottom, Spacing.lg)
                    .opacity(state.phase == .loading ? 0 : 1)
                    // Suppress only the implicit fade tied to loading; leave
                    // sheet/navigation transitions alone.
                    .animation(nil, value: state.phase)
                }
            }
            .softScrollEdges()
            .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: { isWide = $0 }

            if state.phase == .loading {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .secondary))
                    .scaleEffect(1.3)
            }
        }
        // Pull to refresh needs the page to bounce even when it fits the screen;
        // everywhere else content that fits stays put.
        .scrollBounceBehavior(.always, axes: .vertical)
        .refreshable {
            viewModel.send(action: .refresh)
            // `.refreshable` wants to await: wait for Core, so the spinner stays until the account is back.
            for await refreshing in Observations({ viewModel.state.isRefreshing }) where !refreshing { break }
        }
        .meshBackground()
        .navigationTitle(String(localized: .accountNavigationTitle))
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar {
            ToolbarItem {
                Button(String(localized: .accountSettings), systemImage: "gear") {
                    viewModel.send(action: .openSettings)
                }
            }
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

    /// A carousel of one of the account's sections.
    private func section(_ kind: AccountSection.Kind) -> some View {
        HomeSectionView(
            name: String(localized: kind.title),
            albums: state.albums(of: kind),
            onSelect: { viewModel.send(action: .openAlbum(id: $0.id, section: kind)) },
            onSeeAll: { viewModel.send(action: .seeAll(kind)) }
        )
    }

    // MARK: - Profile Card

    private var profileCard: some View {
        ZStack {
            // Soft accent halo above the avatar — clipped to card shape
            Circle()
                .fill(Color.accentPrimarySoft)
                .frame(width: Halo.medium, height: Halo.medium)
                .blur(radius: Blur.haloMedium)
                .offset(y: -80)
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                // Conic-gradient avatar with initials
                ZStack {
                    Circle()
                        .fill(Color.avatarConic)
                        .frame(width: Size.avatar, height: Size.avatar)
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.6), lineWidth: Stroke.thick)
                        )
                        .appShadow(.accentGlow)

                    Text(initials)
                        .textStyle(.avatarInitials, color: .white) // intentional white-on-conic
                }
                .padding(.bottom, Spacing.sm)

                Text(displayName)
                    .textStyle(.displayName)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)

                if let email = state.profile?.email, AccountViewModel.fullName(of: state.profile) != nil {
                    Text(email)
                        .textStyle(.caption)
                        .padding(.top, Spacing.xxs)
                }

                // Gradient "Edit profile" pill
                Button {
                    viewModel.send(action: .editProfile)
                } label: {
                    Text(.accountEditProfile)
                        .textStyle(.bodyEmphasis, color: .primaryTextOnDark)
                        .padding(.horizontal, Spacing.lg)
                        .padding(.vertical, Spacing.xs)
                        .background(
                            Capsule()
                                .fill(Color.accentPrimaryGradient)
                        )
                        .appShadow(.accentGlow)
                }
                .buttonStyle(.plain)
                .padding(.top, Spacing.md)

                // Mini-stats
                HStack {
                    Spacer()
                    miniStat(value: "\(state.rated.count)", label: String(localized: .accountStatRated), color: Color.accentSecondary)
                    Spacer()
                    miniStat(value: state.averageRating?.formatted(.number.precision(.fractionLength(1))) ?? "—", label: String(localized: .accountStatAverage), color: Color.accentPrimary)
                    Spacer()
                }
                .padding(.top, Spacing.lg)
                .padding(.horizontal, Spacing.xxs)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Color.primary.opacity(0.08))
                        .frame(height: Stroke.hairline)
                        .padding(.horizontal, Spacing.xxs)
                }
                .padding(.top, Spacing.md)
            }
            .padding(.vertical, Spacing.lg)
            .padding(.horizontal, Spacing.lg)
            .frame(maxWidth: .infinity)
        }
        .clipShape(RoundedRectangle(cornerRadius: Radius.large, style: .continuous))
        .roundedMaterialBackground()
    }

    private func miniStat(value: String, label: String, color: Color) -> some View {
        VStack(spacing: Spacing.xxs) {
            Text(value)
                .textStyle(.statValueCompact, color: color)
            Text(label)
                .textStyle(.label)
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
