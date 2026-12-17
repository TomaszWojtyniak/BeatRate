//
//  AlbumTracklistView.swift
//  AlbumDetails
//

#if os(iOS)
import AlbumDetails
import SwiftUI
import Models
import CoreUI

struct AlbumTracklistView: View {
    let tracks: [Track]
    /// False where the whole list fits (iPad in landscape): no "Show all".
    var collapses = true
    /// Columns side by side in one card, read down, then across.
    var columns = 1
    var onToggle: (Bool) -> Void = { _ in }

    @State private var isExpanded = false

    private var layout: TracklistLayout {
        TracklistLayout(tracks: tracks, isExpanded: isExpanded, collapses: collapses)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            header
            card
        }
    }

    private var header: some View {
        HStack(spacing: Spacing.xs) {
            Text(.tracklistTitle)
                .textStyle(.titleSection)
            Spacer()
            Text(verbatim: "\(tracks.count)")
                .textStyle(.caption, color: .secondaryText)
                .monospacedDigit()
        }
        .padding(.horizontal, Spacing.md)
    }

    private var card: some View {
        VStack(spacing: 0) {
            if columns > 1 {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(layout.columns(columns).enumerated()), id: \.offset) { index, groups in
                        if index > 0 {
                            Divider()
                        }
                        VStack(spacing: 0) {
                            TracklistContent(groups: groups, showsDiscHeaders: layout.showsDiscHeaders)
                        }
                        .frame(maxWidth: .infinity, alignment: .top)
                    }
                }
            } else {
                TracklistContent(
                    groups: layout.groupedVisible,
                    showsDiscHeaders: layout.showsDiscHeaders
                )
            }

            if layout.canCollapse {
                Divider().padding(.leading, Spacing.md)
                toggleButton
            }
        }
        .padding(.vertical, Spacing.xs)
        .roundedMaterialBackground()
    }

    private var toggleButton: some View {
        Button {
            withAnimation(AppAnimation.smooth) {
                isExpanded.toggle()
            }
            onToggle(isExpanded)
        } label: {
            HStack(spacing: Spacing.sm) {
                Text(isExpanded ? LocalizedStringResource.tracklistShowLess : .tracklistShowAll)
                    .textStyle(.bodyEmphasis, color: .accentPrimaryText)
                    .fixedSize()
                    .frame(width: Size.trackNumberColumn, alignment: .leading)

                Spacer(minLength: Spacing.xs)

                Image(systemName: "chevron.down")
                    .textStyle(.iconRowAccessory, color: .accentPrimaryText)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct TracklistContent: View {
    let groups: [(disc: Int, tracks: [Track])]
    let showsDiscHeaders: Bool

    var body: some View {
        ForEach(Array(groups.enumerated()), id: \.offset) { groupIndex, group in
            if showsDiscHeaders {
                if groupIndex > 0 {
                    Divider().padding(.vertical, Spacing.xs)
                }
                HStack(spacing: Spacing.xs) {
                    Image(systemName: "opticaldisc")
                        .textStyle(.iconChip, color: .secondaryText)
                    Text(.tracklistDisc(number: group.disc))
                        .textStyle(.label, foreground: .tertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.xs)
            }

            ForEach(Array(group.tracks.enumerated()), id: \.element.id) { index, track in
                TrackRow(track: track)
                if index < group.tracks.count - 1 {
                    Divider().padding(.leading, Spacing.md)
                }
            }
        }
    }
}

private struct TrackRow: View {
    let track: Track

    var body: some View {
        HStack(spacing: Spacing.xxs) {
            Text(numberText)
                .textStyle(.caption, color: .secondaryText)
                .monospacedDigit()
                .frame(width: Size.trackNumberColumn, alignment: .leading)

            Text(track.title)
                .textStyle(.bodyEmphasis)
                .lineLimit(2)

            if track.isExplicit {
                Image(systemName: "e.square.fill")
                    .textStyle(.iconChip, color: .secondaryText)
                    .accessibilityLabel(String(localized: .tracklistExplicit))
            }

            Spacer(minLength: Spacing.xs)

            if let duration = track.duration {
                Text(TracklistLayout.duration(duration))
                    .textStyle(.caption, color: .secondaryText)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .contentShape(Rectangle())
    }

    private var numberText: String {
        track.trackNumber.map(String.init) ?? "·"
    }
}

#Preview {
    let tracks: [Track] = (1...12).map { i in
        Track(id: "\(i)", title: "Track \(i)", trackNumber: i, discNumber: 1, duration: 200 + Double(i * 10), isExplicit: i % 3 == 0)
    }
    ScrollView {
        AlbumTracklistView(tracks: tracks)
            .padding(Spacing.lg)
    }
    .meshBackground()
}
#endif
