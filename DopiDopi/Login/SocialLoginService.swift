//
//  SocialLoginService.swift
//  YOGHEE
//
//  소셜 SDK 호출(로그인, 연결 끊기)을 모아 둔 곳
//

import Foundation
import KakaoSDKAuth
import KakaoSDKCommon
import KakaoSDKUser
import NidThirdPartyLogin

enum SocialLoginError: LocalizedError {
    /// 사용자가 로그인 창을 닫거나 동의를 취소함 - 오류로 표시하지 않는다
    case cancelled
    /// 아직 지원하지 않거나 키가 설정되지 않은 로그인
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

    private init() {}

    func login(_ type: SSOType) async throws -> SocialLoginCredential {
        switch type {
        case .kakao: return try await loginWithKakao()
        case .naver: return try await loginWithNaver()
        case .google, .apple: throw SocialLoginError.unavailable(type)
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
        case .google, .apple:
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
extension SocialLoginService {
    /// 앱 시작 시 한 번 호출한다. 키가 없으면(Secrets.xcconfig 미설정) 네이버 로그인만 비활성화된다.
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

    /// 네이버 앱에서 로그인 후 돌아온 URL 처리
    func handleNaverURL(_ url: URL) {
        guard isNaverConfigured else { return }
        _ = NidOAuth.shared.handleURL(url)
    }

    private func loginWithNaver() async throws -> SocialLoginCredential {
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

    nonisolated private static func isNaverCancel(_ error: NidError) -> Bool {
        switch error {
        case .clientError(.canceledByUser): return true
        case .serverError(.authError(let errorCode, _)): return errorCode == "access_denied"
        default: return false
        }
    }

    private static func infoValue(_ key: String) -> String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String, !value.isEmpty else { return nil }
        return value
    }
}
