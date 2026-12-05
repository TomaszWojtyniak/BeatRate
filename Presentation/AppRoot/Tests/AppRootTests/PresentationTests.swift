import Analytics
import Onboarding
import CoreApp
import IntrospectionKit
import Settings
import Testing
@testable import AppRoot

/// Sheets and alerts are TabNavigator state: Core decides whether one is up, the legacy
/// screen still draws what is in it.
struct PresentationTests {
    private func tabsInView(_ harness: Harness) async -> TabNavigator {
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()
        await eventually { !harness.backend.screens.isEmpty }
        return tabs
    }

    @Test func `presenting a sheet shows it over the tab and logs its screen view`() async {
        let harness = Harness(consent: true)
        let tabs = await tabsInView(harness)
        let session = IntrospectionSession(root: tabs)

        tabs.send(action: .present(.settings))

        #expect(tabs.state.sheets == [.settings])
        #expect(harness.backend.screens.last == "settings")
        #expect(session.handle("ls").hasPrefix("Settings\n"))
        #expect(session.handle("ls").hasSuffix(
            "actions SetAnalytics {enabled}, ChangePlayer, Logout, DeleteAccount, Close, dismiss, selectTab {tab}"))
    }

    @Test func `dismissing a sheet returns focus to the screen under it`() async {
        let tabs = await tabsInView(Harness())
        let session = IntrospectionSession(root: tabs)
        tabs.send(action: .present(.editProfile))

        #expect(session.handle("do dismiss") == "ok")

        #expect(tabs.state.sheets.isEmpty)
        #expect(session.handle("ls").hasPrefix("Home\n"))
    }

    @Test func `a sheet opened from a sheet closes back to the first one`() async {
        let tabs = await tabsInView(Harness())
        tabs.send(action: .present(.editProfile))
        tabs.send(action: .present(.favoritesManager))
        #expect(tabs.state.sheets == [.editProfile, .favoritesManager])

        tabs.send(action: .dismissTopSheet)

        #expect(tabs.state.sheets == [.editProfile])
    }

    // Every sheet hangs off the account screen: signing out or deleting the account takes
    // that screen away before Settings' own dismiss runs, and the guest screen must not
    // re-present them.
    @Test func `signing out closes the sheets and the alert over the account`() async {
        let harness = Harness()
        let tabs = await tabsInView(harness)
        harness.session.update(isLoggedIn: true)
        await eventually { tabs.account.state.root.screenName == "account" }
        tabs.send(action: .present(.settings))
        (tabs.sheetModel(.settings) as? SettingsViewModel)?.send(action: .logout)
        await eventually { tabs.state.alert == .logoutConfirm }
        tabs.send(action: .present(.deleteAccount))

        harness.session.update(isLoggedIn: false)
        await eventually { tabs.account.state.root.screenName == "account_guest" }
        tabs.send(action: .confirmAlert)
        await tabs.settled()

        #expect(tabs.state.sheets.isEmpty)
        #expect(tabs.state.alert == nil)
        #expect(harness.splash.logouts == 0)
    }

    @Test func `logging out from settings closes it and shows the guest without the prompt`() async {
        let harness = Harness()
        harness.session.update(isLoggedIn: true)
        let tabs = await tabsInView(harness)
        tabs.send(action: .selectTab(.account))
        let session = IntrospectionSession(root: tabs)
        tabs.send(action: .present(.settings))
        #expect(session.handle("ls").hasPrefix("Settings\n"))

        #expect(session.handle("do Logout") == "ok")
        await eventually { tabs.state.alert == .logoutConfirm }
        #expect(session.handle("do Confirm") == "ok")
        await eventually { tabs.account.state.root.screenName == "account_guest" }
        await tabs.settled()

        #expect(harness.splash.logouts == 1)
        #expect(tabs.state.sheets.isEmpty)
        #expect(harness.session.isPresentingLoginPrompt == false)
    }

    @Test func `a confirmed account deletion closes settings and shows the guest`() async {
        let harness = Harness()
        harness.session.update(isLoggedIn: true)
        let tabs = await tabsInView(harness)
        tabs.send(action: .selectTab(.account))
        let session = IntrospectionSession(root: tabs)
        tabs.send(action: .present(.settings))

        #expect(session.handle("do DeleteAccount") == "ok")
        await eventually { session.handle("ls").hasPrefix("DeleteAccount\n") }
        #expect(session.handle("do Reauthenticated") == "ok")
        await eventually { tabs.account.state.root.screenName == "account_guest" }
        await tabs.settled()

        #expect(harness.splash.deletions == 1)
        #expect(tabs.state.sheets.isEmpty)
        #expect(harness.session.isPresentingLoginPrompt == false)
    }

    @Test func `a new player reaches the open settings`() async {
        let harness = Harness()
        harness.session.update(isLoggedIn: true)
        let tabs = await tabsInView(harness)
        tabs.send(action: .present(.settings))
        let settings = tabs.sheetModel(.settings) as? SettingsViewModel

        harness.players.set(.spotify, for: "u1")
        await eventually { settings?.state.player == .spotify }

        #expect(settings?.state.player == .spotify)
    }

    @Test func `closing a sheet closes the ones opened over it`() async {
        let tabs = await tabsInView(Harness())
        tabs.send(action: .present(.settings))
        tabs.send(action: .present(.deleteAccount))

        tabs.send(action: .dismiss(.settings))

        #expect(tabs.state.sheets.isEmpty)
    }

    @Test(arguments: [
        ([AppSheet.settings], AppSheet.editProfile),
        ([.editProfile], .settings),
        ([.settings], .settings),
        ([], .playerPicker),
        ([], .deleteAccount),
        ([.favoritesShare], .settings),
        ([.settings, .playerPicker], .deleteAccount),
    ])
    func `a sheet opens only where its screen can open it`(open: [AppSheet], next: AppSheet) async {
        let tabs = await tabsInView(Harness())
        open.forEach { tabs.send(action: .present($0)) }

        tabs.send(action: .present(next))

        #expect(tabs.state.sheets == open)
    }

    @Test func `the player picker is pushed on settings and logged by the picker itself`() async {
        let harness = Harness(consent: true)
        let tabs = await tabsInView(harness)
        tabs.send(action: .present(.settings))

        tabs.send(action: .present(.playerPicker))

        #expect(tabs.state.sheets == [.settings, .playerPicker])
        #expect(harness.backend.screens.suffix(2) == ["settings", "music_player_picker"])
        #expect(harness.backend.screenViews.last?["mode"] == "change")
        #expect(IntrospectionSession(root: tabs).handle("ls").hasPrefix("PlayerPicker\n"))
    }

    @Test func `the picker on settings closes once a player is chosen`() async {
        let harness = Harness(consent: true)
        let tabs = await tabsInView(harness)
        tabs.send(action: .present(.settings))
        tabs.send(action: .present(.playerPicker))
        let session = IntrospectionSession(root: tabs)
        #expect(tabs.sheetModel(.playerPicker) is MusicPlayerPickerViewModel)

        #expect(session.handle(#"do Choose {"player":"appleMusic"}"#) == "ok")
        await eventually { tabs.state.sheets == [.settings] }

        #expect(harness.players.current == .appleMusic)
        #expect(tabs.sheetModel(.playerPicker) == nil)
        #expect(session.handle("ls").hasPrefix("Settings\n"))
    }

    @Test(arguments: [(AppSheet.editProfile, "edit_profile"), (.favoritesManager, "favorites_manager"),
                      (.favoritesShare, "favorites_share"), (.settings, "settings")])
    func `each sheet logs its screen view`(sheet: AppSheet, screen: String) async {
        let harness = Harness(consent: true)
        let tabs = await tabsInView(harness)

        tabs.send(action: .present(sheet))

        #expect(harness.backend.screens.last == screen)
    }

    @Test func `the delete account sheet logs its screen view`() async {
        let harness = Harness(consent: true)
        let tabs = await tabsInView(harness)
        tabs.send(action: .present(.settings))

        tabs.send(action: .present(.deleteAccount))

        #expect(harness.backend.screens.last == "delete_account")
    }

    // The share card covers the whole screen: closing it reveals the account again.
    @Test func `closing the full-screen share card logs the screen it uncovers`() async {
        let harness = Harness(consent: true)
        let tabs = await tabsInView(harness)
        tabs.send(action: .present(.favoritesShare))

        tabs.send(action: .dismiss(.favoritesShare))
        await eventually { harness.backend.screens.last == "home" }

        #expect(harness.backend.screens.suffix(2) == ["favorites_share", "home"])
    }

    @Test func `confirming the logout alert reaches settings, cancelling does not`() async {
        let harness = Harness()
        harness.session.update(isLoggedIn: true)
        let tabs = await tabsInView(harness)
        let session = IntrospectionSession(root: tabs)
        tabs.send(action: .present(.settings))
        let settings = tabs.sheetModel(.settings) as? SettingsViewModel

        settings?.send(action: .logout)
        await eventually { tabs.state.alert == .logoutConfirm }
        #expect(session.handle("ls").hasPrefix("LogoutConfirm\n"))
        #expect(session.handle("ls").hasSuffix("actions Confirm, Cancel, selectTab {tab}"))
        #expect(session.handle("do Cancel") == "ok")
        await tabs.settled()
        #expect(harness.splash.logouts == 0)
        #expect(tabs.state.alert == nil)

        settings?.send(action: .logout)
        settings?.send(action: .logout)
        await eventually { tabs.state.alert == .logoutConfirm }
        #expect(session.handle("do Confirm") == "ok")
        tabs.send(action: .confirmAlert)
        tabs.send(action: .cancelAlert)
        await eventually { harness.splash.logouts == 1 }
        await tabs.settled()

        #expect(harness.splash.logouts == 1)
        #expect(tabs.state.alert == nil)
    }
}
