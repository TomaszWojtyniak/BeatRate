//
//  AccountGuestDataModel.swift
//  Account
//

import SwiftUI
import Composition
import CoreApp
import Analytics


@MainActor
@Observable
final class AccountGuestDataModel {
    
    let sessionManager: SessionManager
    private let analyticsManager: AnalyticsManager
    
    init(sessionManager: SessionManager = Graph.current.session,
         analyticsManager: AnalyticsManager = Graph.current.analytics) {
        self.sessionManager = sessionManager
        self.analyticsManager = analyticsManager
    }

    func requestLogin() {
        analyticsManager.log(.guestSignInTap)
        sessionManager.requestLogin(reason: .account)
    }
}
