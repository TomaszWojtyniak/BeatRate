import Analytics
import Composition
import CoreApp
import IntrospectionKit
import Models
import Onboarding
import Testing
@testable import AppRoot

struct AppNavigatorTests {
    // The tabs exist from launch, but access is granted in the splash's explainer: what
    // they read at launch is stale by the time they show.
    @Test func `music access is read again when the tabs come into view`() async {
        let harness = Harness()
        harness.app.musicAccess = false
        let navigator = harness.navigator()
        await eventually { !navigator.tabs.state.hasMusicAccess }

        harness.app.musicAccess = true
        harness.finishSplash()
        await eventually { navigator.tabs.state.hasMusicAccess }

        #expect(navigator.tabs.state.hasMusicAccess)
    }

    // The sign-in splash covers the tabs: the account screen is seen once, after it.
    @Test func `signing in from the account tab logs the account screen once, after the splash`() async {
        let harness = Harness(consent: true)
        let navigator = harness.navigator()
        harness.finishSplash()
        await eventually { harness.backend.screens.last == "home" }
        navigator.tabs.send(action: .selectTab(.account))
        await eventually { harness.backend.screens.last == "account_guest" }

        harness.app.push(true)
        await eventually { navigator.state.phase == .splash }
        try? await Task.sleep(for: .milliseconds(50))
        #expect(!harness.backend.screens.contains("account"))

        harness.players.set(.appleMusic, for: "u1")   // a returning user: no player picker
        harness.finishSplash()
        await eventually { harness.backend.screens.last == "account" }

        #expect(harness.backend.screens.filter { $0 == "account" }.count == 1)
    }

    @Test func `a guest who finishes the splash lands on the tabs and is asked for consent`() async {
        let harness = Harness()
        let navigator = harness.navigator()
        #expect(navigator.state.phase == .splash)

        harness.finishSplash()
        await eventually { navigator.state.phase == .tabs }

        #expect(navigator.state.phase == .tabs)
        #expect(navigator.state.isAskingAnalyticsConsent)
        #expect(navigator.state.analyticsConsent == nil)
    }

    @Test func `a returning user who answered before is not asked again`() async {
        let navigator = Harness(consent: false).navigator()

        #expect(!navigator.state.isAskingAnalyticsConsent)
        #expect(navigator.state.analyticsConsent == false)
    }

    @Test func `a signed-in user without a player goes to the picker and on to the tabs once one is set`() async {
        let harness = Harness()
        harness.app.isLoggedIn = true
        let navigator = harness.navigator()
        await eventually { navigator.state.isLoggedIn }

        harness.finishSplash()
        await eventually { navigator.state.phase == .playerPicker }
        #expect(navigator.playerPicker?.state.mode == .onboarding)

        navigator.playerPicker?.send(action: .choose(.appleMusic))
        await eventually { navigator.state.phase == .tabs }
        #expect(navigator.state.phase == .tabs)
        #expect(navigator.playerPicker == nil)
    }

    @Test func `a first launch goes through the onboarding, then a new splash, to the tabs`() async {
        let harness = Harness()
        let navigator = harness.navigator()
        harness.startOnboarding()
        #expect(navigator.state.phase == .onboarding)
        #expect(!harness.userDefaults.hasFinishedOnboarding)

        for action in [OnboardingViewModel.Action.start, .choosePlayer(.appleMusic), .connect] { navigator.onboarding?.send(action: action) }
        await eventually { navigator.onboarding?.state.step == .albums }
        navigator.onboarding?.send(action: .skipAlbums)
        await eventually { navigator.state.phase == .splash }

        #expect(navigator.onboarding == nil)
        #expect(harness.userDefaults.hasFinishedOnboarding)
        #expect(harness.splashes.count == 2)
        #expect(!harness.splashOffersOnboarding)
        harness.finishSplash()
        #expect(navigator.state.phase == .tabs)
    }

    @Test func `someone with an account signs in from the welcome screen and skips the rest`() async {
        let harness = Harness()
        let navigator = harness.navigator()
        harness.startOnboarding()

        navigator.onboarding?.send(action: .signIn)
        await eventually { navigator.state.loginPrompt == .returning }
        #expect(navigator.state.loginPrompt == .returning)
        harness.app.push(true)
        await eventually { navigator.state.phase == .splash }

        #expect(navigator.state.phase == .splash)
        #expect(navigator.onboarding == nil)
        #expect(harness.userDefaults.hasFinishedOnboarding)
    }

    @Test func `the onboarding ends with the sign-in prompt, and maybe later goes on as a guest`() async {
        let harness = Harness()
        harness.shelves.known = [StubAlbumUseCases.album("1")]
        let navigator = harness.navigator()
        harness.startOnboarding()
        for action in [OnboardingViewModel.Action.start, .choosePlayer(.appleMusic), .connect] { navigator.onboarding?.send(action: action) }
        await eventually { navigator.onboarding?.state.known.isEmpty == false }

        for action in [OnboardingViewModel.Action.toggleAlbum(id: "1"), .rateAlbums, .rate(8), .next] { navigator.onboarding?.send(action: action) }
        await eventually { navigator.onboarding?.login != nil }
        #expect(navigator.onboarding?.login?.state.reason == .onboarding)
        navigator.onboarding?.login?.send(action: .maybeLater)
        await eventually { navigator.state.phase == .splash }

        #expect(harness.shelves.savedRatings.map(\.rating) == [8])
        #expect(navigator.state.phase == .splash)
    }

    // They were in the app before it had an onboarding, or have been through it.
    @Test(arguments: [(true, false), (false, false), (nil, true)] as [(Bool?, Bool)])
    func `a returning guest is not onboarded`(consent: Bool?, finished: Bool) {
        let harness = Harness(consent: consent)
        harness.userDefaults.hasFinishedOnboarding = finished

        let navigator = harness.navigator()

        #expect(!navigator.state.needsOnboarding)
        #expect(!harness.splashOffersOnboarding)
    }

    @Test func `a login after the splash starts a fresh splash`() async {
        let harness = Harness()
        let navigator = harness.navigator()
        harness.finishSplash()
        await eventually { navigator.state.phase == .tabs }

        harness.app.push(true)
        await eventually { navigator.state.phase == .splash }

        #expect(navigator.state.phase == .splash)
        #expect(harness.splashes.count == 2)
        #expect(navigator.splash === harness.splashes.last)
        #expect(harness.session.isLoggedIn)
    }

    @Test(arguments: [true, false])
    func `the launch login state is mirrored into the session`(isLoggedIn: Bool) async {
        let harness = Harness()
        harness.app.isLoggedIn = isLoggedIn
        harness.session.update(isLoggedIn: !isLoggedIn)
        let navigator = harness.navigator()

        await eventually { harness.session.isLoggedIn == isLoggedIn }

        #expect(navigator.state.isLoggedIn == isLoggedIn)
        #expect(harness.session.isLoggedIn == isLoggedIn)
    }

    @Test func `staying signed in does not replay the splash`() async {
        let harness = Harness()
        let navigator = harness.navigator()
        harness.finishSplash()
        await eventually { navigator.state.phase == .tabs }
        harness.app.push(true)
        await eventually { navigator.state.phase == .splash }
        harness.finishSplash()

        harness.app.push(true)
        try? await Task.sleep(for: .milliseconds(50))

        #expect(harness.splashes.count == 2)
    }

    // Restoring a lost login row inside the splash reports a login; a second splash
    // would check, authorize and fetch all over again.
    @Test func `a login while the splash runs does not start another splash`() async {
        let harness = Harness()
        let navigator = harness.navigator()

        harness.app.push(true)
        await eventually { navigator.state.isLoggedIn }

        #expect(navigator.state.isLoggedIn)
        #expect(harness.splashes.count == 1)
    }

    @Test func `logging out clears the analytics and crash user`() async {
        let harness = Harness(consent: true)
        harness.app.isLoggedIn = true
        harness.app.user = User(isLoggedIn: true, userId: "u1")
        let navigator = harness.navigator()
        await eventually { navigator.state.userId == "u1" }
        #expect(harness.crash.userIDs == ["u1"])

        harness.app.push(false)
        await eventually { !navigator.state.isLoggedIn }

        #expect(!harness.session.isLoggedIn)
        #expect(harness.backend.userIDs == ["u1", nil])
        #expect(harness.crash.userIDs == ["u1", nil])
    }

    @Test(arguments: [nil, (false, "u1"), (true, "")] as [(Bool, String)?])
    func `a guest row is not an identity`(row: (isLoggedIn: Bool, userId: String)?) async {
        let harness = Harness(consent: true)
        harness.app.user = row.map { User(isLoggedIn: $0.isLoggedIn, userId: $0.userId) }
        let navigator = harness.navigator()
        try? await Task.sleep(for: .milliseconds(50))

        #expect(navigator.state.userId == nil)
        #expect(harness.crash.userIDs.isEmpty)
    }

    @Test(arguments: [true, false])
    func `answering the consent alert stores it and stops asking`(granted: Bool) async {
        let harness = Harness()
        let navigator = harness.navigator()

        navigator.send(action: granted ? .allowAnalytics : .denyAnalytics)
        navigator.send(action: granted ? .denyAnalytics : .allowAnalytics)

        #expect(!navigator.state.isAskingAnalyticsConsent)
        #expect(navigator.state.analyticsConsent == granted)
        #expect(harness.analytics.consent == granted)
    }

    @Test func `an unreadable user leaves the app unattributed`() async {
        let harness = Harness(consent: true)
        harness.app.failsToLoadUser = true
        let navigator = harness.navigator()
        try? await Task.sleep(for: .milliseconds(50))

        #expect(navigator.state.userId == nil)
        #expect(harness.crash.userIDs.isEmpty)
    }

    @Test func `refusing consent attributes nobody`() async {
        let harness = Harness()
        harness.app.isLoggedIn = true
        harness.app.user = User(isLoggedIn: true, userId: "u1")
        let navigator = harness.navigator()
        await eventually { navigator.state.userId == "u1" }

        navigator.send(action: .denyAnalytics)

        #expect(harness.backend.userIDs.isEmpty)
        #expect(harness.crash.userIDs == ["u1"])
    }

    @Test func `granting consent identifies a signed-in user`() async {
        let harness = Harness()
        harness.app.isLoggedIn = true
        harness.app.user = User(isLoggedIn: true, userId: "u1")
        let navigator = harness.navigator()
        await eventually { navigator.state.userId == "u1" }
        #expect(harness.backend.userIDs.isEmpty)

        navigator.send(action: .allowAnalytics)

        #expect(harness.backend.userIDs == ["u1"])
    }

    @Test func `consent changed in settings shows on the app node`() async {
        let harness = Harness(consent: true)
        let navigator = harness.navigator()

        harness.analytics.setConsent(false)
        await eventually { navigator.state.analyticsConsent == false }

        #expect(navigator.state.analyticsConsent == false)
    }

    @Test func `a requested login shows the prompt with its reason`() async {
        let harness = Harness()
        let navigator = harness.navigator()

        navigator.requestLogin(.rating)
        await eventually { navigator.state.loginPrompt == .rating }
        #expect(navigator.state.loginPrompt == .rating)

        navigator.send(action: .dismissLoginPrompt)

        #expect(navigator.state.loginPrompt == nil)
    }

    @Test func `a signed-in user's login request is ignored`() async {
        let harness = Harness()
        harness.app.isLoggedIn = true
        let navigator = harness.navigator()
        await eventually { navigator.state.isLoggedIn }

        navigator.requestLogin(.rating)

        #expect(navigator.state.loginPrompt == nil)
        #expect(navigator.loginPrompt == nil)
    }

    @Test func `signing in closes the login prompt`() async {
        let harness = Harness()
        let navigator = harness.navigator()
        navigator.requestLogin(.account)
        await eventually { navigator.loginPrompt != nil }

        harness.app.push(true)
        await eventually { navigator.state.isLoggedIn }

        #expect(navigator.state.loginPrompt == nil)
        #expect(navigator.loginPrompt == nil)
    }

    @Test func `the prompt has its own view model while it is up`() async {
        let harness = Harness()
        let navigator = harness.navigator()

        navigator.requestLogin(.rating)
        await eventually { navigator.loginPrompt?.state.hashedNonce != nil }

        #expect(navigator.loginPrompt?.state.reason == .rating)
        let listing = IntrospectionSession(root: navigator).handle("ls")
        #expect(listing.hasPrefix("LoginPrompt\n"))
        #expect(listing.hasSuffix("actions SignIn, AppleSheetOpened, SheetFailed {failure}, DismissFailure, MaybeLater, dismiss"))

        navigator.send(action: .dismissLoginPrompt)
        #expect(navigator.loginPrompt == nil)
    }

    @Test func `maybe later closes the prompt through the navigator`() async {
        let harness = Harness()
        let navigator = harness.navigator()
        navigator.requestLogin(.account)
        await eventually { navigator.loginPrompt != nil }

        navigator.loginPrompt?.send(action: .maybeLater)
        await eventually { navigator.state.loginPrompt == nil }

        #expect(navigator.loginPrompt == nil)
    }

    @Test func `the node shows the prompt over consent and consent over the tabs`() async {
        let harness = Harness()
        harness.app.isLoggedIn = true
        let navigator = harness.navigator()
        let session = IntrospectionSession(root: navigator)
        await eventually { navigator.state.isLoggedIn }
        #expect(session.handle("ls").hasPrefix("Splash\n"))

        harness.finishSplash()
        await eventually { navigator.state.phase == .playerPicker }
        #expect(session.handle("ls").hasPrefix("PlayerPicker\n"))
        #expect(session.handle("ls").contains(#""mode":"onboarding""#))

        harness.players.set(.appleMusic, for: "u1")
        await eventually { navigator.state.phase == .tabs }
        #expect(session.handle("ls").hasPrefix("AnalyticsConsent\n"))
        #expect(session.handle("ls").hasSuffix("actions AllowAnalytics, DenyAnalytics"))

        harness.app.push(false)
        await eventually { !navigator.state.isLoggedIn }
        navigator.requestLogin(.account)
        await eventually { navigator.state.loginPrompt != nil }
        #expect(session.handle("ls").hasPrefix("LoginPrompt\n"))
        #expect(session.handle("ls").contains(#""reason":"account""#))
        #expect(session.handle("do dismiss") == "ok")

        #expect(session.handle("do DenyAnalytics") == "ok")
        #expect(session.handle("ls").hasPrefix("Home\n"))
    }

    @Test func `allow analytics from the node stores consent`() async {
        let harness = Harness()
        let navigator = harness.navigator()
        harness.finishSplash()
        await eventually { navigator.state.phase == .tabs }

        #expect(IntrospectionSession(root: navigator).handle("do AllowAnalytics") == "ok")

        #expect(navigator.state.analyticsConsent == true)
    }

    @Test func `the root builds one graph and shows the navigator`() {
        let app = BeatRateApp(edges: .stub())

        #expect(app.introspectionNode.name == "App")
        #expect(app.introspectionNode.state as? AppNavigator.State == app.navigator.state)
        #expect(app.navigator.state.phase == .splash)
    }
}
