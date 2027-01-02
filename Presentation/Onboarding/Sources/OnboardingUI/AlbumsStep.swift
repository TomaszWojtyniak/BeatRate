//
//  AlbumsStep.swift
//  Onboarding
//

#if !LOGIC_ONLY
import CoreUI
import Models
import Onboarding
import SwiftUI

/// What the user listened to lately, ready to rate; without a history, albums most people know.
struct AlbumsStep: View {
    let viewModel: OnboardingViewModel
    /// The search sheet is only this page's way to more albums: view state.
    @State private var isSearching = false
    @ScaledMetric(relativeTo: .subheadline) private var cover = Size.shelfCover
    @Environment(\.isRegularWidth) private var isRegularWidth

    private var state: OnboardingViewModel.State { viewModel.state }
    private var hasHistory: Bool { !state.recent.isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                // The title depends on the history, so it waits for it instead of changing.
                if !state.isLoadingHistory { header }
                if state.isLoadingAlbums {
                    ProgressView().frame(maxWidth: .infinity)
                }
                section(.onboardingAlbumsFound, state.found)
                section(.onboardingAlbumsRecent, state.recent)
                // Not before the history, which would push them down the page.
                if !state.isLoadingHistory { section(.onboardingAlbumsKnown, state.known) }
            }
            .scenePadding(.horizontal)
            .padding(.bottom, Spacing.lg)
        }
        .safeAreaBar(edge: .bottom) {
            if !state.selected.isEmpty {
                Button { viewModel.send(action: .rateAlbums) } label: {
                    Text(.onboardingAlbumsRate(count: state.selected.count))
                        .textStyle(.headline, color: .white)
                        .frame(maxWidth: .infinity)
                }
                .mainButton()
                .readableContentWidth()
                .padding(Spacing.lg)
                .transition(.opacity)
            }
        }
        // `RootView` softens the top only; here the covers pass under the button's bar too.
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        .animation(AppAnimation.quick, value: state.selected.isEmpty)
        .sensoryFeedback(.selection, trigger: state.selected.count)
        .sheet(isPresented: $isSearching) {
            AlbumSearchSheet(viewModel: viewModel) { isSearching = false }
                .tint(Color.ink)
                .adaptiveSheet([.large], overRegularWidth: isRegularWidth)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(hasHistory ? .onboardingAlbumsTitle : .onboardingAlbumsTitleKnown)
                .textStyle(.pageTitle)
                .accessibilityAddTraits(.isHeader)
            Text(.onboardingAlbumsMessage(count: OnboardingViewModel.maxAlbums)).textStyle(.body, color: .secondary)
            Button(String(localized: .onboardingAlbumsSearch), systemImage: "magnifyingglass") { isSearching = true }
                .sideButton()
                .padding(.top, Spacing.xs)
        }
    }

    @ViewBuilder private func section(_ title: LocalizedStringResource, _ albums: [AlbumModel]) -> some View {
        if !albums.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(title)
                    .textStyle(.section)
                    .accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: min(cover, Size.shelfCoverMax)), spacing: Spacing.md,
                                             alignment: .top)], spacing: Spacing.lg) {
                    ForEach(albums) { album in
                        PickableAlbum(album: album, isSelected: state.isSelected(album.id),
                                      isDimmed: !state.canPickMore && !state.isSelected(album.id)) {
                            viewModel.send(action: .toggleAlbum(id: album.id))
                        }
                    }
                }
            }
        }
    }
}

/// An album to pick: an ink ring and a check once it is; faded when no more can be.
private struct PickableAlbum: View {
    let album: AlbumModel
    let isSelected: Bool
    let isDimmed: Bool
    let onTap: () -> Void

    private var data: AppleMusicAlbumData { album.appleMusicAlbumData }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                AlbumCover(url: data.coverUrl)
                    .overlay {
                        if isSelected {
                            RoundedRectangle(cornerRadius: Radius.medium).strokeBorder(Color.ink, lineWidth: Spacing.xxs)
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .symbolRenderingMode(.palette)
                                .font(AppTextStyle.icon.font)
                                .foregroundStyle(.white, Color.inkFill)
                                .padding(Spacing.xs)
                        }
                    }
                    .padding(.bottom, Spacing.xs)
                Text(data.title).textStyle(.itemTitle)
                Text(data.artist).textStyle(.caption)
            }
            .lineLimit(1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(isDimmed ? 0.4 : 1)
        .disabled(isDimmed)
        .animation(AppAnimation.quick, value: isSelected)
        .animation(AppAnimation.quick, value: isDimmed)
        .accessibilityLabel("\(data.title), \(data.artist)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Any other album in the catalog; a tap picks it and goes back to the page.
private struct AlbumSearchSheet: View {
    let viewModel: OnboardingViewModel
    let close: () -> Void

    private var state: OnboardingViewModel.State { viewModel.state }

    var body: some View {
        NavigationStack {
            List(state.results) { album in
                Button {
                    if !state.isSelected(album.id) { viewModel.send(action: .toggleAlbum(id: album.id)) }
                    finish()
                } label: {
                    AlbumRow(album: album)
                }
                .buttonStyle(.plain)
                .disabled(!state.canPickMore && !state.isSelected(album.id))
            }
            .listStyle(.plain)
            .overlay {
                if state.isSearching && state.results.isEmpty {
                    ProgressView()
                } else if state.results.isEmpty && !state.query.isEmpty {
                    ContentUnavailableView.search(text: state.query)
                }
            }
            .searchable(text: Binding(get: { state.query }, set: { viewModel.send(action: .query($0)) }),
                        prompt: Text(.onboardingAlbumsSearch))
            .navigationTitle(String(localized: .onboardingAlbumsSearch))
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: .onboardingClose), systemImage: "xmark", action: finish)
                }
            }
        }
        .sheetSizing()
    }

    private func finish() {
        viewModel.send(action: .query(""))
        close()
    }
}
#endif
