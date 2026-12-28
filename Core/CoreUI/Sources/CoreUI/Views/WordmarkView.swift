//
//  WordmarkView.swift
//  CoreUI
//

import SwiftUI

/// The name, set in the brand's expanded face rather than drawn, so it follows the text
/// size and takes the foreground style.
public struct WordmarkView: View {
    private let style: AppTextStyle

    public init(style: AppTextStyle = .display) {
        self.style = style
    }

    public var body: some View {
        Text(verbatim: "BeatRate")
            .textStyle(style)
    }
}
