//
//  AlbumTracklistView.swift
//  AlbumDetails
//

#if !LOGIC_ONLY
import AlbumDetails
import CoreUI
import Models
import SwiftUI

/// The tracks, then the label and copyright, on the sleeve's colour.
struct AlbumTracklistView: View {
    let tracks: [Track]
    /// False where the list has a column of its own: no "Show all".
    let collapses: Bool
    let credits: [String]
    let onToggle: (Bool) -> Void

    @State private var isExpanded = false

    var body: some View {
        let layout = TracklistLayout(tracks: tracks, isExpanded: isExpanded, collapses: collapses)
        VStack(alignment: .leading, spacing: 0) {
            if !tracks.isEmpty {
                HStack(alignment: .firstTextBaseline) {
                    Text(.tracklistTitle).textStyle(.section).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text(verbatim: "\(tracks.count)").textStyle(.detail).monospacedDigit()
                }
                .padding(.vertical, Spacing.sm)
            }

            ForEach(layout.groupedVisible, id: \.disc) { group in
                if layout.showsDiscHeaders {
                    Label(String(localized: .tracklistDisc(number: group.disc)), systemImage: "opticaldisc")
                        .textStyle(.itemTitle, color: .secondary)
                        .padding(.top, Spacing.md)
                        .padding(.bottom, Spacing.xs)
                        .accessibilityAddTraits(.isHeader)
                }
                ForEach(group.tracks) { track in
                    TrackRow(track: track)
                    // The system's own line is near white on a Mac: only its shape is kept.
                    Divider().hidden().overlay(Color.sleeveDivider)
                }
            }

            if layout.canCollapse {
                Button {
                    withAnimation(AppAnimation.smooth) { isExpanded.toggle() }
                    onToggle(isExpanded)
                } label: {
                    Text(isExpanded ? LocalizedStringResource.tracklistShowLess : .tracklistShowAll)
                        .textStyle(.headline)
                        .frame(maxWidth: .infinity, minHeight: Size.trackRow, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: Spacing.xxs) {
                ForEach(credits, id: \.self) { Text($0) }
            }
            .textStyle(.caption)
            .padding(.vertical, Spacing.md)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct TrackRow: View {
    let track: Track

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Text(track.trackNumber.map(String.init) ?? "·")
                .textStyle(.body, color: .secondary)
                .monospacedDigit()
                .frame(minWidth: Size.trackNumberColumn, alignment: .leading)
            HStack(spacing: Spacing.xs) {
                Text(track.title).textStyle(.body)
                if track.isExplicit {
                    Image(systemName: "e.square.fill")
                        .textStyle(.caption)
                        .accessibilityLabel(String(localized: .tracklistExplicit))
                }
            }
            Spacer(minLength: 0)
            if let duration = track.duration {
                Text(TracklistLayout.duration(duration)).textStyle(.detail).monospacedDigit()
            }
        }
        .padding(.vertical, Spacing.xxs)
        .frame(minHeight: Size.trackRow)
        .accessibilityElement(children: .combine)
    }
}
#endif
