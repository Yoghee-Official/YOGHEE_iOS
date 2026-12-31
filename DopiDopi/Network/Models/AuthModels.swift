import Foundation

enum SSOType: String, CaseIterable {
    case kakao = "k"
    case google = "g"
    case apple = "a"
    case naver = "n"
    
    var displayName: String {
        switch self {
        case .kakao: return "카카오"
        case .google: return "구글"
        case .apple: return "애플"
        case .naver: return "네이버"
        }
    }
}

/// 소셜 SDK 로그인으로 얻은, 서버 로그인에 필요한 값
struct SocialLoginCredential {
    let ssoType: SSOType
    let token: String
    /// 네이버 전용. 회원 탈퇴 시 서버가 연동 해제에 사용
    var refreshToken: String? = nil
    /// 구글은 serverAuthCode, 애플은 authorizationCode. 회원 탈퇴 시 서버가 연결 해제에 사용
    var serverAuthCode: String? = nil
}

struct SSOLoginResponse: Codable {
    let code: Int?
    let status: String?
    let data: SSOLoginData?
}

struct SSOLoginData: Codable {
    let accessToken: String
    let refreshToken: String
}

// 에러 응답 모델
struct AuthErrorResponse: Codable {
    let error: String?
    let message: String?
}

// MARK: - 일반 로그인
//struct LoginRequest: Codable {
//    let userId: String
//    let password: String
//}
