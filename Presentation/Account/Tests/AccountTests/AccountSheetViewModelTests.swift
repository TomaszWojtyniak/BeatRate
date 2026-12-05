import Analytics
import IntrospectionKit
import Models
import Testing
@testable import Account

struct EditProfileViewModelTests {
    private let outcome = SheetOutcome<[String]>()

    private func viewModel(first: String? = "Ada", last: String? = "Lovelace", saveDelay: Duration = .zero) -> EditProfileViewModel {
        EditProfileViewModel(
            profile: FirebaseUserProfile(email: "a@b.c", firstName: first, lastName: last),
            save: { [outcome] in
                if saveDelay > .zero { try? await Task.sleep(for: saveDelay) }
                outcome.saved.append([$0, $1])
            },
            editFavorites: { [outcome] in outcome.favoritesEdits += 1 },
            close: { [outcome] in outcome.closes += 1 })
    }

    @Test func `the names start from the profile`() {
        #expect(viewModel().state.firstName == "Ada")
        #expect(viewModel(first: nil, last: nil).state.lastName == "")
    }

    @Test(arguments: [("", "", false, false), ("Bo", "", false, true), ("", "Li", false, true), ("Bo", "Li", true, false)])
    func `a profile needs a name and no save in flight`(first: String, last: String, isSaving: Bool, canSave: Bool) {
        var state = EditProfileViewModel.State(firstName: "", lastName: "")
        state.isSaving = isSaving

        #expect(state.canSave(firstName: first, lastName: last) == canSave)
    }

    @Test func `saving waits for the account, then closes`() async {
        let viewModel = viewModel(saveDelay: .milliseconds(20))

        viewModel.send(action: .save(firstName: "Bo", lastName: "Li"))
        #expect(viewModel.state.isSaving)
        viewModel.send(action: .cancel)
        viewModel.send(action: .editFavorites)
        viewModel.send(action: .save(firstName: "X", lastName: "Y"))
        await viewModel.settled()

        #expect(outcome.saved == [["Bo", "Li"]])
        #expect(outcome.closes == 1)
        #expect(outcome.favoritesEdits == 0)
        #expect(viewModel.state.isSaving == false)
    }

    @Test func `a profile with both names empty cannot be saved`() async {
        let viewModel = viewModel()

        viewModel.send(action: .save(firstName: "", lastName: ""))
        await viewModel.settled()

        #expect(outcome.saved.isEmpty)
        #expect(outcome.closes == 0)
    }

    @Test func `the node lists every action and they reach the view model`() async {
        let viewModel = viewModel()
        let node = IntrospectionSession(root: viewModel)

        #expect(node.handle("ls").hasPrefix("EditProfile\n"))
        #expect(node.handle("ls").hasSuffix("actions Save {firstName, lastName}, EditFavorites, Cancel"))
        #expect(node.handle("do EditFavorites") == "ok")
        await viewModel.settled()
        #expect(node.handle("do Cancel") == "ok")
        await viewModel.settled()
        #expect(node.handle(#"do Save {"firstName":"Bo","lastName":"Li"}"#) == "ok")
        await viewModel.settled()

        #expect(outcome.favoritesEdits == 1)
        #expect(outcome.saved == [["Bo", "Li"]])
        #expect(outcome.closes == 2)
    }
}

struct FavoritesShareViewModelTests {
    private let analytics: AnalyticsManager
    private let backend: StubAnalyticsBackend
    private let outcome = SheetOutcome<Never>()

    init() {
        (analytics, backend) = makeAnalytics()
    }

    private func viewModel() -> FavoritesShareViewModel {
        FavoritesShareViewModel(
            profile: FirebaseUserProfile(email: "a@b.c", firstName: "Ada", lastName: "Lovelace"),
            albums: [Fixture.album("a")], analytics: analytics, close: { [outcome] in outcome.closes += 1 })
    }

    @Test func `the card carries the full name and the favorites`() {
        let viewModel = viewModel()

        #expect(viewModel.state.name == "Ada Lovelace")
        #expect(viewModel.state.albums.map(\.id) == ["a"])
    }

    @Test func `a card without a full name carries no name`() {
        let viewModel = FavoritesShareViewModel(profile: FirebaseUserProfile(email: "a@b.c", firstName: "Ada", lastName: nil),
                                                albums: [], analytics: analytics, close: {})

        #expect(viewModel.state.name == "")
    }

    @Test func `the node lists every action, sharing is logged and close closes`() async {
        let viewModel = viewModel()
        let node = IntrospectionSession(root: viewModel)

        #expect(node.handle("ls").hasPrefix("FavoritesShare\n"))
        #expect(node.handle("ls").hasSuffix("actions ShareImage, Close"))
        #expect(node.handle("do ShareImage") == "ok")
        #expect(node.handle("do Close") == "ok")
        await viewModel.pending?.value

        #expect(backend.logged(.favoritesShareImageTap))
        #expect(outcome.closes == 1)
    }
}
