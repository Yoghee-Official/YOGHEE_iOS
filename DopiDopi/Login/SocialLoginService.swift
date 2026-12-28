//
//  SocialLoginService.swift
//  YOGHEE
//
//  소셜 SDK 호출(로그인, 연결 끊기)을 모아 둔 곳
//

import UIKit
import AuthenticationServices
import GoogleSignIn
import KakaoSDKAuth
import KakaoSDKCommon
import KakaoSDKUser
import NidThirdPartyLogin

enum SocialLoginError: LocalizedError {
    /// 사용자가 로그인 창을 닫거나 동의를 취소함 - 오류로 표시하지 않는다
    case cancelled
    /// 키가 설정되지 않은 로그인, 또는 앱에서 연결을 끊을 수 없는 로그인
    case unavailable(SSOType)
    case missingToken

    var errorDescription: String? {
        switch self {
        case .cancelled: return nil
        case .unavailable(let type): return "\(type.displayName) 로그인은 아직 준비 중이에요."
        case .missingToken: return "로그인 토큰을 받지 못했습니다."
        }
    }
}

@MainActor
final class SocialLoginService {
    static let shared = SocialLoginService()

    /// Info.plist의 CFBundleURLSchemes, 네이버 개발자센터의 URL Scheme과 같아야 한다
    private static let naverURLScheme = "dopidopinaver"

    /// 초기화하지 않고 NidOAuth를 쓰면 앱이 종료되므로, 호출 전에 반드시 확인한다
    private var isNaverConfigured = false
    /// 키나 URL 스킴 없이 GIDSignIn으로 로그인하면 앱이 종료되므로, 호출 전에 반드시 확인한다
    private var isGoogleConfigured = false

    private init() {}

    /// 앱 시작 시 한 번 호출한다. 키가 없는 로그인(Secrets.xcconfig 미설정)만 비활성화된다.
    func configure() {
        configureNaver()
        configureGoogle()
    }

    /// 로그인 후 앱으로 돌아온 URL 처리 (카카오는 YOGHEEApp에서 처리)
    func handleURL(_ url: URL) {
        if isGoogleConfigured, GIDSignIn.sharedInstance.handle(url) { return }
        if isNaverConfigured { _ = NidOAuth.shared.handleURL(url) }
    }

    func login(_ type: SSOType) async throws -> SocialLoginCredential {
        switch type {
        case .kakao: return try await loginWithKakao()
        case .naver: return try await loginWithNaver()
        case .google: return try await loginWithGoogle()
        case .apple: return try await loginWithApple()
        }
    }

    /// 소셜 계정과 앱의 연결을 끊는다. (회원 탈퇴 시 서버가 끊지 못한 경우)
    func unlink(_ type: SSOType) async throws {
        switch type {
        case .kakao:
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                UserApi.shared.unlink { error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume()
                    }
                }
            }
        case .naver:
            guard isNaverConfigured else { throw SocialLoginError.unavailable(type) }
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                NidOAuth.shared.disconnect { result in
                    continuation.resume(with: result.mapError { $0 as Error })
                }
            }
        case .google:
            guard isGoogleConfigured else { throw SocialLoginError.unavailable(type) }
            // 앱을 다시 켠 뒤에는 로그인 정보를 먼저 불러와야 연결을 끊을 수 있다
            if GIDSignIn.sharedInstance.currentUser == nil {
                _ = try await GIDSignIn.sharedInstance.restorePreviousSignIn()
            }
            try await GIDSignIn.sharedInstance.disconnect()
        case .apple:
            // 애플은 앱에서 연결을 끊는 기능이 없다. 서버가 끊지 못하면 사용자가 iOS 설정에서 직접 끊어야 한다
            throw SocialLoginError.unavailable(type)
        }
    }
}

// MARK: - 카카오
private extension SocialLoginService {
    func loginWithKakao() async throws -> SocialLoginCredential {
        let token: String = try await withCheckedThrowingContinuation { continuation in
            let completion: (OAuthToken?, Error?) -> Void = { oauthToken, error in
                if let error {
                    continuation.resume(throwing: Self.isKakaoCancel(error) ? SocialLoginError.cancelled : error)
                } else if let oauthToken {
                    continuation.resume(returning: oauthToken.accessToken)
                } else {
                    continuation.resume(throwing: SocialLoginError.missingToken)
                }
            }

            // 카카오톡 앱이 없으면 웹으로 로그인
            if UserApi.isKakaoTalkLoginAvailable() {
                UserApi.shared.loginWithKakaoTalk(completion: completion)
            } else {
                UserApi.shared.loginWithKakaoAccount(completion: completion)
            }
        }
        return SocialLoginCredential(ssoType: .kakao, token: token)
    }

    nonisolated static func isKakaoCancel(_ error: Error) -> Bool {
        guard let error = error as? SdkError else { return false }
        if error.isClientFailed { return error.getClientError().reason == .Cancelled }
        if error.isAuthFailed { return error.getAuthError().reason == .AccessDenied }
        return false
    }
}

// MARK: - 네이버
private extension SocialLoginService {
    func configureNaver() {
        guard let clientId = Self.infoValue("NAVER_CLIENT_ID"),
              let clientSecret = Self.infoValue("NAVER_CLIENT_SECRET") else {
            print("⚠️ 네이버 로그인 키가 없습니다. Config/Secrets.example.xcconfig를 참고해 설정해 주세요.")
            return
        }
        NidOAuth.shared.initialize(
            appName: "도피도피",
            clientId: clientId,
            clientSecret: clientSecret,
            urlScheme: Self.naverURLScheme
        )
        isNaverConfigured = true
    }

    func loginWithNaver() async throws -> SocialLoginCredential {
        guard isNaverConfigured else { throw SocialLoginError.unavailable(.naver) }

        return try await withCheckedThrowingContinuation { continuation in
            NidOAuth.shared.requestLogin { result in
                switch result {
                case .success(let login):
                    continuation.resume(returning: SocialLoginCredential(
                        ssoType: .naver,
                        token: login.accessToken.tokenString,
                        refreshToken: login.refreshToken.tokenString
                    ))
                case .failure(let error):
                    continuation.resume(throwing: Self.isNaverCancel(error) ? SocialLoginError.cancelled : error)
                }
            }
        }
    }

    nonisolated static func isNaverCancel(_ error: NidError) -> Bool {
        switch error {
        case .clientError(.canceledByUser): return true
        case .serverError(.authError(let errorCode, _)): return errorCode == "access_denied"
        default: return false
        }
    }
}

// MARK: - 구글
private extension SocialLoginService {
    func configureGoogle() {
        guard let clientId = Self.infoValue("GOOGLE_IOS_CLIENT_ID"),
              let webClientId = Self.infoValue("GOOGLE_WEB_CLIENT_ID"),
              Self.hasGoogleURLScheme(for: clientId) else {
            print("⚠️ 구글 로그인 키가 없거나 형식이 다릅니다. Config/Secrets.example.xcconfig를 참고해 설정해 주세요.")
            return
        }
        // serverClientID를 넣어야 서버가 쓸 serverAuthCode를 받는다
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientId, serverClientID: webClientId)
        isGoogleConfigured = true
    }

    func loginWithGoogle() async throws -> SocialLoginCredential {
        guard isGoogleConfigured, let presenter = Self.topViewController() else {
            throw SocialLoginError.unavailable(.google)
        }

        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
            return SocialLoginCredential(
                ssoType: .google,
                token: result.user.accessToken.tokenString,
                serverAuthCode: result.serverAuthCode
            )
        } catch let error as GIDSignInError where error.code == .canceled {
            throw SocialLoginError.cancelled
        }
    }

    /// 구글 로그인 창이 앱으로 돌아올 때 쓰는 스킴(클라이언트 ID를 점 단위로 뒤집은 값)이 등록돼 있는지 확인
    static func hasGoogleURLScheme(for clientId: String) -> Bool {
        let scheme = clientId.split(separator: ".").reversed().joined(separator: ".")
        let urlTypes = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]] ?? []
        return urlTypes
            .flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
            .contains { $0.caseInsensitiveCompare(scheme) == .orderedSame }
    }

    static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed { top = presented }
        return top
    }
}

// MARK: - 애플
private extension SocialLoginService {
    func loginWithApple() async throws -> SocialLoginCredential {
        guard let window = Self.topViewController()?.view.window else {
            throw SocialLoginError.unavailable(.apple)
        }

        let credential: ASAuthorizationAppleIDCredential
        do {
            credential = try await AppleLoginRequest(window: window).perform()
        } catch let error as ASAuthorizationError where error.code == .canceled {
            throw SocialLoginError.cancelled
        }

        guard let identityToken = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else {
            throw SocialLoginError.missingToken
        }
        // authorizationCode는 1회용이고 5분만 유효하므로 저장하지 않고 바로 서버로 보낸다
        return SocialLoginCredential(
            ssoType: .apple,
            token: identityToken,
            serverAuthCode: credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
        )
    }
}

/// 애플 로그인 창 한 번의 요청과 결과
@MainActor
private final class AppleLoginRequest: NSObject {
    private let window: UIWindow
    private var controller: ASAuthorizationController?
    private var continuation: CheckedContinuation<ASAuthorizationAppleIDCredential, Error>?

    init(window: UIWindow) {
        self.window = window
    }

    func perform() async throws -> ASAuthorizationAppleIDCredential {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation

            let request = ASAuthorizationAppleIDProvider().createRequest()
            // 서버가 이메일로 회원을 찾는다. 이름은 서버가 받지 않으므로 요청하지 않는다
            request.requestedScopes = [.email]

            let controller = ASAuthorizationController(authorizationRequests: [request])
            controller.delegate = self
            controller.presentationContextProvider = self
            self.controller = controller
            controller.performRequests()
        }
    }

    private func finish(_ result: Result<ASAuthorizationAppleIDCredential, Error>) {
        continuation?.resume(with: result)
        continuation = nil
        controller = nil
    }
}

extension AppleLoginRequest: ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
            finish(.failure(SocialLoginError.missingToken))
            return
        }
        finish(.success(credential))
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        finish(.failure(error))
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        window
    }
}

private extension SocialLoginService {
    static func infoValue(_ key: String) -> String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String, !value.isEmpty else { return nil }
        return value
    }
}
