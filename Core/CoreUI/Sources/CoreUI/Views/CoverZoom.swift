//
//  CoverZoom.swift
//  CoreUI
//

import SwiftUI

/// Remembers which cover opened which page of a stack, so the page grows out of it. Written
/// during view updates on purpose, so not observable.
public final class CoverZoom<Page: Hashable> {
    private let taps: CoverTaps
    /// A page opened by anything but a cover (a row, the CLI) is here too, with nil, so it
    /// never takes the next cover's tap for its own.
    private var sources: [Page: String?] = [:]

    public init(_ taps: CoverTaps) {
        self.taps = taps
    }

    /// The cover that opened `page`: the last one tapped when the page first asks.
    /// - Parameter path: The pages now in the stack; what is known of others is dropped.
    public func source(of page: Page, in path: [Page]) -> String? {
        if let known = sources[page] { return known }
        sources = sources.filter { path.contains($0.key) }
        let source = taps.last
        taps.last = nil
        sources[page] = .some(source)
        return source
    }
}

/// The last cover tapped in a stack. The covers write it, `CoverZoom` reads it.
public final class CoverTaps {
    let namespace: Namespace.ID
    var last: String?

    public init(_ namespace: Namespace.ID) {
        self.namespace = namespace
    }
}

public extension EnvironmentValues {
    @Entry var coverTaps: CoverTaps?
}

public extension View {
    /// On a pushed page: it grows out of the cover that opened it. macOS has no such transition.
    @ViewBuilder func zoomed(from source: String?, in taps: CoverTaps?) -> some View {
        #if os(macOS)
        self
        #else
        if let taps, let source {
            navigationTransition(.zoom(sourceID: source, in: taps.namespace))
        } else {
            self
        }
        #endif
    }

    /// On a cover: the page it opens grows out of it.
    @ViewBuilder internal func zoomSource(_ id: String, in taps: CoverTaps?) -> some View {
        if let taps { matchedTransitionSource(id: id, in: taps.namespace) } else { self }
    }
}
