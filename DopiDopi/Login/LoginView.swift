//
//  LoginView.swift
//  YOGHEE
//
//  간편로그인 화면 (MB_MO_7)
//  Created by 0ofKim on 8/3/25.
//

import SwiftUI

struct LoginView: View {
    @StateObject private var container = LoginContainer()
    
    private let loginTypes: [SSOType] = [.apple, .google, .naver, .kakao]
    
    var body: some View {
        VStack(spacing: 0) {
            Image("LoginLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 120.ratio(), height: 24.ratio())
                .accessibilityLabel("YOGHEE")
            
            VStack(spacing: 5.ratio()) {
                Text("간편하게")
                    .foregroundColor(.MindOrange)
                Text("로그인 해보세요!")
                    .foregroundColor(.DarkBlack)
            }
            .pretendardFont(.bold, size: 20)
            .padding(.top, 44.ratio())
            
            VStack(spacing: 20.ratio()) {
                ForEach(loginTypes, id: \.self) { type in
                    loginButton(type)
                }
            }
            .padding(.top, 34.ratio())
            .disabled(container.state.isLoading)
            
            // 문구가 나타나도 버튼 위치가 움직이지 않도록 자리를 고정한다
            Text(container.state.errorMessage ?? " ")
                .pretendardFont(size: 12)
                .foregroundColor(.red)
                .multilineTextAlignment(.center)
                .frame(height: 48.ratio(), alignment: .top)
                .padding(.top, 20.ratio())
                .padding(.horizontal, 24.ratio())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.SandBeige.ignoresSafeArea())
        .overlay {
            if container.state.isLoading {
                ProgressView()
            }
        }
        .navigationBarHidden(true)
    }
    
    private func loginButton(_ type: SSOType) -> some View {
        let style = type.loginButtonStyle
        return Button {
            container.handleIntent(.socialLogin(type))
        } label: {
            HStack(spacing: style.spacing.ratio()) {
                Image(style.icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: style.iconSize.width.ratio(), height: style.iconSize.height.ratio())
                Text(style.title)
                    .pretendardFont(.bold, size: 12)
                    .tracking(-0.408)
                    .foregroundColor(style.foreground)
            }
            .frame(width: 217.ratio(), height: 48.ratio())
            .background(style.background, in: Capsule())
        }
        .overlay(alignment: .topTrailing) {
            if container.state.recentLogin == type {
                Text("최근 로그인한 계정!")
                    .pretendardFont(.bold, size: 12)
                    .tracking(-0.408)
                    .foregroundColor(.CleanWhite)
                    .fixedSize()
                    .padding(.horizontal, 8.ratio())
                    .padding(.vertical, 4.ratio())
                    .background(Color.MindOrange, in: Capsule())
                    .offset(x: 12.ratio(), y: -16.ratio())
                    .allowsHitTesting(false)
            }
        }
    }
}

// MARK: - 버튼 디자인
private struct LoginButtonStyle {
    let title: String
    let icon: String
    let iconSize: CGSize
    let spacing: CGFloat
    let foreground: Color
    let background: Color
}

private extension SSOType {
    var loginButtonStyle: LoginButtonStyle {
        switch self {
        case .apple:
            return LoginButtonStyle(title: "Apple 로그인", icon: "LoginApple", iconSize: CGSize(width: 17.565, height: 21.59),
                                    spacing: 8, foreground: .CleanWhite, background: .DarkBlack)
        case .google:
            return LoginButtonStyle(title: "Google 로그인", icon: "LoginGoogle", iconSize: CGSize(width: 21.373, height: 21.818),
                                    spacing: 8, foreground: .DarkBlack, background: Color(hex: "F2F2F2"))
        case .naver:
            return LoginButtonStyle(title: "네이버 로그인", icon: "LoginNaver", iconSize: CGSize(width: 16, height: 16),
                                    spacing: 21, foreground: .CleanWhite, background: Color(hex: "03A94D"))
        case .kakao:
            return LoginButtonStyle(title: "카카오 로그인", icon: "LoginKakao", iconSize: CGSize(width: 18, height: 18),
                                    spacing: 20, foreground: .DarkBlack, background: Color(hex: "FEE500"))
        }
    }
}

#Preview {
    LoginView()
}
