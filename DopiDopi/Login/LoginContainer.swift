//
//  LoginContainer.swift
//  YOGHEE
//
//  Created by 0ofKim on 8/3/25.
//

import SwiftUI

// MARK: - Intent
enum LoginIntent {
    case socialLogin(SSOType)
}

// MARK: - State
struct LoginState {
    var isLoading: Bool = false
    var errorMessage: String? = nil
    /// "최근 로그인한 계정!" 말풍선을 붙일 로그인
    var recentLogin: SSOType? = nil
}

@MainActor
class LoginContainer: ObservableObject {
    @Published private(set) var state: LoginState
    
    init() {
        state = LoginState(recentLogin: AuthManager.shared.lastSSOType)
    }
    
    func handleIntent(_ intent: LoginIntent) {
        switch intent {
        case .socialLogin(let type):
            performSocialLogin(type)
        }
    }
    
    /// 소셜 SDK 로그인 → 서버 로그인. 성공하면 AuthManager.isAuthenticated가 바뀌어 화면이 닫힌다.
    private func performSocialLogin(_ type: SSOType) {
        guard !state.isLoading else { return }
        state.errorMessage = nil
        
        Task {
            defer { state.isLoading = false }
            do {
                let credential = try await SocialLoginService.shared.login(type)
                // 카카오톡·네이버 앱에서 로그인을 끝내지 않고 돌아오면 SDK가 결과를 주지 않을 수 있어,
                // 버튼은 서버 로그인 중에만 잠근다
                state.isLoading = true
                try await AuthManager.shared.loginWithSSO(credential)
            } catch SocialLoginError.cancelled {
                // 사용자가 직접 취소한 경우는 안내하지 않는다
            } catch let error as SocialLoginError {
                state.errorMessage = error.errorDescription
            } catch APIError.serverError(_, _, let message) {
                state.errorMessage = message
            } catch {
                print("❌ \(type.displayName) 로그인 실패: \(error)")
                state.errorMessage = "로그인에 실패했어요. 잠시 후 다시 시도해 주세요."
            }
        }
    }
}
