//
//  LogomarkView.swift
//  CoreUI
//

import SwiftUI

/// The BeatRate mark: a lowercase b whose bowl is a record. It takes the foreground
/// style, `ink` on a page and white on the brand blue.
///
/// The artwork is a template vector in the app target's asset catalog (`AppLogomark`), the
/// same drawing as the app icon's, so it doesn't render in a CoreUI-only preview.
public struct LogomarkView: View {
    private let size: CGFloat

    public init(size: CGFloat = Size.mark) {
        self.size = size
    }

    public var body: some View {
        Image("AppLogomark")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
