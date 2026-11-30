import AuthenticationServices
import Observation
import SwiftUI

/// Who is signed in. Reading never needs an account; signing in is for backup and sync.
@MainActor @Observable
final class Account: NSObject {
    enum Provider: String { case apple, google }

    private(set) var userID = UserDefaults.standard.string(forKey: "account.id")
    private(set) var name = UserDefaults.standard.string(forKey: "account.name") ?? ""
    private(set) var email = UserDefaults.standard.string(forKey: "account.email") ?? ""
    private(set) var provider = Provider(rawValue: UserDefaults.standard.string(forKey: "account.provider") ?? "")
    var error: String?

    /// Your profile picture, kept on this iPhone.
    private(set) var photo: Data? = try? Data(contentsOf: Account.photoURL)
    private static var photoURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("profile-photo.jpg")
    }

    /// When this account was first signed in on this iPhone.
    private(set) var joined = UserDefaults.standard.object(forKey: "account.joined") as? Date

    var signedIn: Bool { userID != nil }
    var providerName: String { provider == .google ? "Google" : "Apple" }
    var initial: String { String((name.isEmpty ? email : name).prefix(1)).uppercased() }
    var displayName: String { name.isEmpty ? (email.isEmpty ? "Reader" : email) : name }

    // MARK: Apple

    func signInWithApple() {
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.fullName, .email]
        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        controller.performRequests()
    }

    // MARK: Google

    func signInWithGoogle() {
        // Needs a Google Cloud client ID and the GoogleSignIn package; both come with the
        // App Store setup, alongside the server that keeps accounts.
        error = "Google sign-in is switched on with the App Store version. Everything else works without an account."
    }

    func rename(_ newName: String) {
        name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(name, forKey: "account.name")
    }

    /// Saves a picture as a small square-ish JPEG, or removes it.
    func setPhoto(_ data: Data?) {
        guard let data, let image = UIImage(data: data) else {
            photo = nil; try? FileManager.default.removeItem(at: Self.photoURL); return
        }
        let side: CGFloat = 400
        let scale = side / min(image.size.width, image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let small = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        photo = small.jpegData(compressionQuality: 0.85)
        try? photo?.write(to: Self.photoURL)
    }

    func signOut() {
        for key in ["id", "name", "email", "provider"] { UserDefaults.standard.removeObject(forKey: "account.\(key)") }
        UserDefaults.standard.removeObject(forKey: "account.joined")
        userID = nil; name = ""; email = ""; provider = nil; joined = nil
        setPhoto(nil)
    }

    #if DEBUG
    /// Testing only: sign-in needs the paid developer account, so this fills in a pretend one.
    func pretendSignIn() { store(id: "preview", name: "Marian Gasinu", email: "you@example.com", provider: .apple) }
    #endif

    fileprivate func store(id: String, name: String?, email: String?, provider: Provider) {
        userID = id
        if let name, !name.isEmpty { self.name = name }
        if let email, !email.isEmpty { self.email = email }
        self.provider = provider
        if joined == nil { joined = .now; UserDefaults.standard.set(joined, forKey: "account.joined") }
        let d = UserDefaults.standard
        d.set(id, forKey: "account.id"); d.set(self.name, forKey: "account.name")
        d.set(self.email, forKey: "account.email"); d.set(provider.rawValue, forKey: "account.provider")
    }
}

extension Account: ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    nonisolated func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else { return }
        let id = credential.user
        let name = [credential.fullName?.givenName, credential.fullName?.familyName].compactMap { $0 }.joined(separator: " ")
        let email = credential.email
        Task { @MainActor in store(id: id, name: name, email: email, provider: .apple); Haptics.success() }
    }

    nonisolated func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        let code = (error as? ASAuthorizationError)?.code
        guard code != .canceled else { return }
        Task { @MainActor in
            self.error = "Sign in with Apple isn’t available in this test build yet. It turns on with the App Store version."
        }
    }

    nonisolated func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
        }
    }
}
