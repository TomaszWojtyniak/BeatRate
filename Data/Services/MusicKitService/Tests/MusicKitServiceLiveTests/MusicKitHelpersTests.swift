#if os(iOS)
import Testing
@testable import MusicKitServiceLive

struct SubscriptionTimeoutTests {

    @Test func `value is returned as soon as it arrives`() async {
        let value = await MusicKitService.value(within: .seconds(5)) { 7 }

        #expect(value == 7)
    }

    // Accounts without Apple Music never yield a subscription; the launch must not hang.
    @Test func `silent operation gives up after the timeout`() async {
        let value: Int? = await MusicKitService.value(within: .milliseconds(10)) {
            for await value in AsyncStream<Int>(unfolding: { try? await Task.sleep(for: .seconds(60)); return nil }) {
                return value
            }
            return nil
        }

        #expect(value == nil)
    }

    @Test func `operation that finds nothing gives nothing`() async {
        let value: Int? = await MusicKitService.value(within: .seconds(5)) { nil }

        #expect(value == nil)
    }
}
#endif
