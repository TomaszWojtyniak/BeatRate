import FirebaseService
import Testing

struct AppleSignInCredentialTests {
    @Test func `the nonce hash matches SHA-256`() {
        #expect(AppleSignInCredential.hashedNonce("nonce") == "78377b525757b494427f89014f97d79928f3938d14eb51e20fb5dec9834eb304")
    }
}
