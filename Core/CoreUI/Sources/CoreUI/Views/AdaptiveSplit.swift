//
//  AdaptiveSplit.swift
//  CoreUI
//
//  Created by Claude on 13/12/2026.
//

import SwiftUI

/// A screen of two parts that fills a portrait iPhone (`compact`) and, when the
/// window has room, shows the parts as two halves: side by side in a wide window,
/// one above the other in a tall one. A tall window counts as roomy when it is
/// regular or at least `Size.splitMinWidth` wide (a sheet on iPhone Duo opened tall
/// is compact but far wider than an iPhone). On iOS 27.1+ in a regular width the
/// halves sit in a `FoldArrangement`, which keeps each on its own side of the fold
/// of a partially folded iPhone Duo (book and laptop poses). A compact tall window
/// (a sheet on iPhone Duo opened tall) shows the halves as one centred block.
public struct AdaptiveSplit<Compact: View, Primary: View, Secondary: View>: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var size: CGSize = .zero

    private let compact: Compact
    private let primary: Primary
    private let secondary: Secondary

    public init(
        @ViewBuilder compact: () -> Compact,
        @ViewBuilder primary: () -> Primary,
        @ViewBuilder secondary: () -> Secondary
    ) {
        self.compact = compact()
        self.primary = primary()
        self.secondary = secondary()
    }

    private var isWide: Bool { size.width > size.height }

    /// `FoldArrangement` needs iOS 27.1.
    private static var canFold: Bool {
        if #available(iOS 27.1, *) { return true }
        return false
    }

    public var body: some View {
        Group {
            switch AdaptiveSplitLayout.choose(size: size, horizontalSizeClass: horizontalSizeClass,
                                              canFold: Self.canFold) {
            case .compact:
                compact
            case .fold:
                if #available(iOS 27.1, *) {
                    FoldArrangement {
                        pane(primary, anchor: isWide ? .center : .bottom)
                    } secondary: {
                        pane(secondary, anchor: isWide ? .center : .top)
                    }
                }
            case .sideBySide:
                HStack(spacing: .zero) {
                    pane(primary, anchor: .center)
                    pane(secondary, anchor: .center)
                }
            case .centred:
                // One centred block: the halves hug each other.
                pane(VStack(spacing: Spacing.xl) { primary; secondary }, anchor: .center)
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
    }

    /// One half. It scrolls when its content is taller than the half (laptop pose,
    /// iPhone Duo closed in landscape), so text never gets squeezed and cut, and
    /// otherwise sits at `anchor`: centred side by side, hugging the other half when
    /// stacked. It clips what scrolls out of it, so stacked halves never draw into
    /// each other across the fold.
    private func pane(_ content: some View, anchor: UnitPoint) -> some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                content
            }
            .frame(maxWidth: Size.readableContent)
            .padding(Spacing.lg)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(anchor, for: .alignment)
    }
}

/// How `AdaptiveSplit` lays out its two parts in a window of a given size.
enum AdaptiveSplitLayout: Equatable {
    /// The portrait-iPhone screen as it is.
    case compact
    /// The halves in a `FoldArrangement`, each on its own side of the fold.
    case fold
    /// The halves side by side.
    case sideBySide
    /// The halves stacked as one centred block.
    case centred

    /// A regular width splits at the fold where the system can arrange views
    /// (`canFold`, iOS 27.1+) and otherwise by the window's shape. A compact width
    /// splits only with room: side by side when wider than tall (iPhone landscape,
    /// iPhone Duo closed as a tent), one centred block when at least
    /// `Size.splitMinWidth` wide (a sheet on iPhone Duo opened tall); a portrait
    /// iPhone, or a window not measured yet, keeps `compact`.
    static func choose(size: CGSize, horizontalSizeClass: UserInterfaceSizeClass?, canFold: Bool) -> Self {
        let isWide = size.width > size.height
        if horizontalSizeClass == .regular {
            if canFold { return .fold }
            return isWide ? .sideBySide : .centred
        }
        if isWide { return .sideBySide }
        if size.width >= Size.splitMinWidth { return .centred }
        return .compact
    }
}

/// A split `ArrangementView` whose halves meet at the middle of the screen, not of
/// its safe area: on iPhone Duo that middle is the fold, so the halves stay on
/// either side of it both flat and partially folded. The arrangement ignores the
/// container safe area, and each half gets back as much of it as the half
/// overlaps (status bar, back button, the vertical tab bar). Partially folded, the
/// arrangement places the halves on the display's halves whatever the safe area,
/// so the overlap is measured, not assumed.
@available(iOS 27.1, *)
public struct FoldArrangement<Primary: View, Secondary: View>: View {
    @State private var safeFrame: CGRect = .zero

    private let primary: Primary
    private let secondary: Secondary

    public init(@ViewBuilder primary: () -> Primary, @ViewBuilder secondary: () -> Secondary) {
        self.primary = primary()
        self.secondary = secondary()
    }

    public var body: some View {
        ArrangementView {
            primary.modifier(PaneSafeArea(safeFrame: safeFrame))
        } secondary: {
            secondary.modifier(PaneSafeArea(safeFrame: safeFrame))
        }
        .arrangementViewStyle(.split)
        .ignoresSafeArea(.container)
        // The safe area, measured outside the arrangement that ignores it.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { safeFrame = $0 }
    }
}

/// Insets a half by the part of it that lies outside `safeFrame`.
struct PaneSafeArea: ViewModifier {
    let safeFrame: CGRect
    @State private var frame: CGRect = .zero

    func body(content: Content) -> some View {
        // The half's frame comes from the arrangement, never from the inset content,
        // so measuring it cannot feed back into it.
        Color.clear
            .overlay { content.safeAreaPadding(Self.insets(pane: frame, safeFrame: safeFrame)) }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
    }

    /// How far `pane` reaches past `safeFrame` on each side, both in the same
    /// (global) space: what of the status bar, the back button or a vertical tab
    /// bar it overlaps. Nothing until both have been measured.
    static func insets(pane: CGRect, safeFrame: CGRect) -> EdgeInsets {
        guard !safeFrame.isEmpty, !pane.isEmpty else { return EdgeInsets() }
        return EdgeInsets(
            top: max(.zero, safeFrame.minY - pane.minY),
            leading: max(.zero, safeFrame.minX - pane.minX),
            bottom: max(.zero, pane.maxY - safeFrame.maxY),
            trailing: max(.zero, pane.maxX - safeFrame.maxX)
        )
    }
}
