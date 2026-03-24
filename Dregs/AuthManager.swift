//
//  AuthManager.swift
//  Dregs
//
//  Created by Sean Williams on 3/24/26.
//
import Foundation
import Combine
import UIKit
import AuthenticationServices
import Supabase

final class AuthManager: ObservableObject {
    static let shared = AuthManager()
    
    @Published var isLoggedIn: Bool = false
    @Published var userEmail: String? = nil
    
    static let sessionDidChangeNotification = Notification.Name("AuthManager.sessionDidChange")
    
    private(set) var session: Session? {
        didSet {
            NotificationCenter.default.post(name:Self.sessionDidChangeNotification, object:session)
        }
    }
    
    private init() {}
    
    let client = SupabaseClient(
        supabaseURL: URL(string:"https://auth.wagbit.com")!,
        supabaseKey: "sb_publishable_KlmmuD2vY31mGef44pVynQ_XYjqCNyU"
    )
    
    func signIn(email: String, password: String) async throws {
        let session = try await client.auth.signIn(
            email: email,
            password: password
        )
        
        DispatchQueue.main.async {
            self.isLoggedIn = true
            self.userEmail = session.user.email
        }
        try await ensureDriverRole()
    }
    
    // MARK: - Sign in with Apple
    func signInWithApple(presentationAnchor: ASPresentationAnchor) async throws {
        let appleIDProvider = ASAuthorizationAppleIDProvider()
        let request = appleIDProvider.createRequest()
        request.requestedScopes = [.fullName, .email]

        let controller = ASAuthorizationController(authorizationRequests: [request])
        let delegate = AppleAuthDelegate()
        controller.delegate = delegate
        controller.presentationContextProvider = delegate
        delegate.presentationAnchor = presentationAnchor

        let credential = try await delegate.performAuthorization(with: controller)

        guard let identityTokenData = credential.identityToken,
              let identityToken = String(data: identityTokenData, encoding: .utf8) else {
            throw NSError(domain: "AuthManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to retrieve Apple identity token"]) 
        }

        // Use Supabase Sign in with ID Token (Apple)
        let session = try await client.auth.signInWithIdToken(
            credentials: .init(
                provider: .apple,
                idToken: identityToken,
                accessToken: nil,
                nonce: credential.state
            )
        )
        self.session = session
        try await ensureDriverRole()
    }
    
    private final class AppleAuthDelegate: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
        fileprivate var continuation: CheckedContinuation<ASAuthorizationAppleIDCredential, Error>?
        fileprivate var presentationAnchor: ASPresentationAnchor?

        func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
            if let anchor = presentationAnchor {
                return anchor
            }
            // Derive from any active window scene
            if let windowScene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first,
               let scene = windowScene as UIWindowScene? {
                return ASPresentationAnchor(windowScene: scene)
            }
            // Search through all scenes' windows for safety
            for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                return ASPresentationAnchor(windowScene: scene)
            }
            // We must have a scene to present on iOS 26+; fail loudly in debug.
            assertionFailure("No UIWindowScene available for ASAuthorizationController presentation.")
            // As a non-crashing fallback in release, try again to find any scene and otherwise return the provided anchor (if any).
            let anyScene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
            precondition(anyScene != nil, "A UIWindowScene is required to present Sign in with Apple on iOS 26+.")
            return ASPresentationAnchor(windowScene: anyScene!)
        }

        func performAuthorization(with controller: ASAuthorizationController) async throws -> ASAuthorizationAppleIDCredential {
            return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<ASAuthorizationAppleIDCredential, Error>) in
                self.continuation = continuation
                controller.performRequests()
            }
        }

        func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
            if let credential = authorization.credential as? ASAuthorizationAppleIDCredential {
                continuation?.resume(returning: credential)
            } else {
                continuation?.resume(throwing: NSError(domain: "AuthManager", code: -2, userInfo: [NSLocalizedDescriptionKey: "Invalid Apple credential"]))
            }
            continuation = nil
        }

        func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
            continuation?.resume(throwing: error)
            continuation = nil
        }
    }
    
    // MARK: - Session & Role Helpers
    func signOut() async throws {
        try await client.auth.signOut()
        self.session = nil
    }

    func restoreSession() async {
        do {
            let currentSession = try await client.auth.session
            self.session = currentSession
        } catch {
            self.session = nil
        }
    }

    var currentUser: User? { client.auth.currentUser }

    /// Ensure the authenticated user has metadata role == "driver". This enables RLS policies targeting the driver role.
    private func ensureDriverRole() async throws {
        guard let user = client.auth.currentUser else { return }
        var metadata = user.userMetadata // [String: AnyJSON]
        // Safely extract a String from AnyJSON
        let currentRole: String? = {
            if let value = metadata["role"] {
                if case let .string(str) = value { return str }
            }
            return nil
        }()
        if currentRole == "driver" { return }
        // Assign using the enum case for AnyJSON
        metadata["role"] = .string("driver")
        _ = try await client.auth.update(user: .init(data: metadata))
    }
    
    public func updateOrganizationMetadata(_ organization: String) async throws {
        guard let user = client.auth.currentUser else { return }
        var metadata = user.userMetadata
        metadata["organization"] = .string(organization)
        _ = try await client.auth.update(user: .init(data: metadata))
    }
}

