//
//  Presenter.swift
//  CoreUI
//

import CoreApp
import SwiftUI

/// How a legacy screen shows a sheet or an alert whose state lives in Core
/// (`TabNavigator`): it asks to present, and binds its `.sheet` / `.alert` to what Core
/// holds, so a swipe-down or a button reaches Core too. The app installs a live one
/// in the environment; the default does nothing, for previews.
public struct Presenter {
    /// The sheets that are up, the last one on top.
    public var sheets: () -> [AppSheet]
    public var present: (AppSheet) -> Void
    public var dismiss: (AppSheet) -> Void
    public var alert: () -> AppAlert?
    public var showAlert: (AppAlert, @escaping () -> Void) -> Void
    /// Confirm (true) or Cancel (false) on the alert that is up.
    public var answerAlert: (Bool) -> Void
    /// The view model behind a sheet that is up; the screen drawing the sheet casts it.
    public var model: (AppSheet) -> AnyObject?

    public init(
        sheets: @escaping () -> [AppSheet] = { [] },
        present: @escaping (AppSheet) -> Void = { _ in },
        dismiss: @escaping (AppSheet) -> Void = { _ in },
        alert: @escaping () -> AppAlert? = { nil },
        showAlert: @escaping (AppAlert, @escaping () -> Void) -> Void = { _, _ in },
        answerAlert: @escaping (Bool) -> Void = { _ in },
        model: @escaping (AppSheet) -> AnyObject? = { _ in nil }
    ) {
        self.sheets = sheets
        self.present = present
        self.dismiss = dismiss
        self.alert = alert
        self.showAlert = showAlert
        self.answerAlert = answerAlert
        self.model = model
    }

    /// For `.sheet(isPresented:)`, `.fullScreenCover` and `.navigationDestination(isPresented:)`
    /// on the screen that shows `sheet`: the tab (`over: nil`) or the sheet it opens over.
    /// The same sheet over another parent is not this screen's to show.
    public func binding(_ sheet: AppSheet, over parent: AppSheet? = nil) -> Binding<Bool> {
        Binding(
            get: {
                let sheets = sheets()
                guard let index = sheets.firstIndex(of: sheet) else { return false }
                return index == 0 ? parent == nil : sheets[index - 1] == parent
            },
            set: { isOn in isOn ? present(sheet) : dismiss(sheet) }
        )
    }

    /// For `.alert(isPresented:)`. Every button answers with `answerAlert`; the closing
    /// write is ignored, as SwiftUI may make it before the button's action and a Cancel
    /// sent then would drop the Confirm that follows.
    public func binding(_ alert: AppAlert) -> Binding<Bool> {
        Binding(get: { self.alert() == alert }, set: { _ in })
    }
}

extension EnvironmentValues {
    @Entry public var presenter = Presenter()
}
