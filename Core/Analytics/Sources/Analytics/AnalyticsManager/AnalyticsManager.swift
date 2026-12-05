//
//  AnalyticsManager.swift
//  Analytics
//
//  Created by Tomasz Wojtyniak on 28/05/2025.
//

import Foundation
import Observation
import OSLog

@MainActor @Observable
public final class AnalyticsManager {
    
    // Off until the user opts in: GDPR needs consent before any analytics
    // identifier is stored. Info.plist's FIREBASE_ANALYTICS_COLLECTION_ENABLED
    // keeps the SDK itself quiet until then.
    @ObservationIgnored private var isEnabled: Bool = false

    private static let consentKey = "analyticsConsent"
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let backend: AnalyticsBackend

    /// The app passes `FirebaseAnalyticsBackend`; tests pass a recording stub.
    public init(defaults: UserDefaults, backend: AnalyticsBackend) {
        self.defaults = defaults
        self.backend = backend
        consent = defaults.object(forKey: Self.consentKey) as? Bool
        Logger.analytics.info("Analytics Manager initialized")
    }

    /// The user's answer to the consent prompt; nil until they've been asked.
    public private(set) var consent: Bool?

    /// Records the user's choice and applies it. Revoking also wipes the
    /// analytics instance ID so nothing collected so far stays linked to them.
    public func setConsent(_ granted: Bool) {
        defaults.set(granted, forKey: Self.consentKey)
        consent = granted
        setAnalyticsEnabled(granted)
        if !granted {
            backend.resetData()
        }
    }

    public func setAnalyticsEnabled(_ enabled: Bool) {
        isEnabled = enabled
        backend.setConsent(analyticsGranted: enabled)
        backend.setCollectionEnabled(enabled)
        Logger.analytics.info("Analytics collection \(enabled ? "enabled" : "disabled")")
    }
    
    public func setUserProperty(_ value: String?, forName name: String) {
        guard isEnabled else { return }
        
        backend.setUserProperty(value, forName: name)
        
        Logger.analytics.debug("Set user property: \(name) = \(value ?? "nil")")
    }
    
    public func log(_ event: AnalyticsEvent) {
        guard isEnabled else { return }

        let parameters = event.parameters
        backend.logEvent(event.name, parameters: parameters.isEmpty ? nil : parameters)

        Logger.analytics.debug("Logged event: \(event.name) \(parameters)")
    }

    public func setUserId(_ userId: String?) {
        guard isEnabled else { return }
        
        backend.setUserID(userId)
        
        Logger.analytics.debug("Set user ID: \(userId ?? "nil")")
    }
}

/// The Firebase calls `AnalyticsManager` makes, so tests can record them instead.
public protocol AnalyticsBackend {
    func setConsent(analyticsGranted: Bool)
    func setCollectionEnabled(_ enabled: Bool)
    func resetData()
    func setUserProperty(_ value: String?, forName name: String)
    func logEvent(_ name: String, parameters: [String: Any]?)
    func setUserID(_ userId: String?)
}
