//
//  Platform.swift
//  CoreUI
//
//  The few UIKit-only things the views use, with their macOS counterparts, so the
//  views build for both without an `#if` at every call site.
//

import SwiftUI

#if os(macOS)
import AppKit

public typealias PlatformImage = NSImage

public extension Image {
    init(platformImage: NSImage) { self.init(nsImage: platformImage) }
}

/// macOS has no size classes. A Mac window is treated as regular; the views that
/// care also check the width they get.
// ponytail: always regular, derive it from the window width if narrow Mac windows need the compact layouts.
// Internal: other modules would see it next to the SDK's unavailable one and call it
// ambiguous. They read `isRegularWidth` / `isCompactHeight`.
enum UserInterfaceSizeClass: Sendable { case compact, regular }

extension EnvironmentValues {
    var horizontalSizeClass: UserInterfaceSizeClass? { .regular }
    var verticalSizeClass: UserInterfaceSizeClass? { .regular }
}

// Stand-ins for iOS-only modifiers, so the views keep one spelling. Swift ranks
// these above the SDK's unavailable declarations of the same name.
public extension View {
    /// macOS has no full-screen cover: a sheet.
    func fullScreenCover<Content: View>(isPresented: Binding<Bool>,
                                        @ViewBuilder content: @escaping () -> Content) -> some View {
        sheet(isPresented: isPresented, content: content)
    }
}

public extension ToolbarPlacement {
    /// The window's toolbar stands in for the navigation bar.
    static var navigationBar: ToolbarPlacement { .windowToolbar }
}

public extension URL {
    /// Privacy & Security › Media & Apple Music in System Settings.
    static let appSettings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Media")
}
#else
import UIKit
#endif

public extension EnvironmentValues {
    /// A regular horizontal size class (always, on macOS).
    var isRegularWidth: Bool { horizontalSizeClass == .regular }
    /// A compact vertical size class (never, on macOS).
    var isCompactHeight: Bool { verticalSizeClass == .compact }
}

public extension View {
    /// On the content of a scrolling page: room under the large title, and more on a Mac,
    /// where there is none and the first section would touch the toolbar.
    func pageTop() -> some View {
        #if os(macOS)
        padding(.top, Spacing.lg)
        #else
        padding(.top, Spacing.xs)
        #endif
    }

    /// On the root of every sheet's content. A Mac sheet otherwise takes its content's
    /// ideal height, which for a list or a scroll view is next to nothing (Settings
    /// showed only its Done button); `.form` gives it a form's size instead. iOS
    /// keeps its own sizing.
    func sheetSizing() -> some View {
        #if os(macOS)
        presentationSizing(.form)
        #else
        self
        #endif
    }
}

#if !os(macOS)

public typealias PlatformImage = UIImage

public extension Image {
    init(platformImage: UIImage) { self.init(uiImage: platformImage) }
}

public extension URL {
    /// The app's page in Settings.
    static let appSettings = URL(string: UIApplication.openSettingsURLString)
}
#endif
