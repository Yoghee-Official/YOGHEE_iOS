import Foundation
import Alamofire

extension APIService {
    /// SSO 로그인 콜백 처리
    /// - Parameters:
    ///   - credential: 소셜 SDK에서 받은 토큰과 SSO 타입 (k: 카카오, g: 구글, n: 네이버)
    /// - Returns: JWT 토큰이 포함된 응답
    func ssoLogin(_ credential: SocialLoginCredential) async throws -> SSOLoginResponse {
        var parameters: Parameters = [
            "token": credential.token,
            "sso": credential.ssoType.rawValue
        ]
        if let refreshToken = credential.refreshToken {
            parameters["refreshToken"] = refreshToken
        }
        if let serverAuthCode = credential.serverAuthCode {
            parameters["serverAuthCode"] = serverAuthCode
        }
        
        return try await get(endPoint: "/auth/sso/callback", parameters: parameters)
    }
    
    /// 토큰 갱신 (자동 로그인 유지)
        /// - Parameters:
        ///   - accessToken: 현재 accessToken
        ///   - refreshToken: 현재 refreshToken
        /// - Returns: 새로운 토큰이 포함된 응답
        func refreshLoginToken(accessToken: String, refreshToken: String) async throws -> SSOLoginResponse {
            let parameters: Parameters = [
                "accessToken": accessToken,
                "refreshToken": refreshToken
            ]
            
            return try await post(endPoint: "/auth/refresh", parameters: parameters)
        }

    /// 로그아웃 (POST /auth/logout) - 서버의 리프레시 토큰 무효화
    func logout() async throws {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let _: APIEmptyResponse = try await post(endPoint: "/auth/logout", parameters: nil, headers: headers)
    }
}
