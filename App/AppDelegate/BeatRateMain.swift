//
//  BeatRateMain.swift
//  BeatRate
//
//  Created by Tomasz Wojtyniak on 23/05/2025.
//

import Analytics
import AppRoot
import AppRootUI
import Composition
import CompositionLive
import CoreUI
import SwiftUI
#if DEBUG
import IntrospectionKit
#endif

/// The iOS and macOS host: builds the root on the real SDKs and shows it. The CLI is the other host.
@main
struct BeatRateMain: App {
    /// Built in `init`: `Edges.live()` configures Firebase first, and the root starts
    /// loading at once.
    private let app: BeatRateApp
    #if DEBUG
    @State private var server: IntrospectionServer?
    #endif

    init() {
        app = BeatRateApp(edges: .live())
        CrashLogger.shared.configure()
    }

    var body: some Scene {
        WindowGroup {
            RootView(navigator: app.navigator)
            #if DEBUG
                .task { startServer() }
            #endif
        }
        #if os(macOS)
        .defaultSize(Size.windowDefault)
        .windowResizability(.contentMinSize)
        #endif
    }

    #if DEBUG
    /// `nc localhost 7777` gives the same ls/do as the headless CLI, against the running app.
    private func startServer() {
        guard server == nil else { return }
        do {
            server = try IntrospectionServer(port: 7777, session: IntrospectionSession(root: app))
            server?.start()
        } catch {
            print("IntrospectionServer could not start: \(error)")
        }
    }
    #endif
}
