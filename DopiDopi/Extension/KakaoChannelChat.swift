//
//  KakaoChannelChat.swift
//  DopiDopi
//
//  도피도피 카카오톡 채널 채팅 연결 (고객센터 문의)
//  - 마이페이지 문의하기(A18 확인 후)와 연결 오류 화면(ER_MO_1/2 "고객센터로 문의하기")에서 공통 사용
//  - 우리 서버를 거치지 않으므로 서비스 연결 오류 상황에서도 문의 경로로 쓸 수 있다
//

import SwiftUI
import UIKit
import KakaoSDKTalk

enum KakaoChannelChat {
    static let channelPublicId = "_xcExhvn"

    /// 카카오톡 채널 채팅을 연다. (카카오톡 미설치 시 SDK가 웹으로 연결)
    /// - Parameter onFailure: 연결 실패 시 메인 스레드에서 호출
    static func open(onFailure: @escaping @MainActor () -> Void) {
        TalkApi.shared.chatChannel(channelPublicId: channelPublicId) { error in
            guard let error else { return }
            print("❌ [KakaoChannelChat] 카카오톡 채널 채팅 연결 실패: \(error)")
            Task { @MainActor in onFailure() }
        }
    }

    /// 카카오톡 채널 채팅을 열고, 실패하면 브라우저로 채널 채팅 웹 페이지를 연다.
    /// 얼럿을 띄울 자리가 마땅치 않은 화면(연결 오류 화면 등)에서 사용한다.
    static func openWithWebFallback() {
        open {
            guard let url = TalkApi.shared.makeUrlForChatChannel(channelPublicId: channelPublicId) else { return }
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - 문의하기 → A18 얼럿 → 카카오톡 채널 채팅

/// 네비게이션 바 우측 "문의하기"(1c) 공통 처리.
/// A18 얼럿(닫기/확인)을 띄우고, 확인 시 카카오톡 채널 채팅으로 연결한다. 연결 실패 시 안내 얼럿 노출.
/// 얼럿이 네비게이션 바까지 덮도록 `customNavigationBar` 다음에 붙인다.
private struct KakaoChannelChatAlertModifier: ViewModifier {
    @Binding var isPresented: Bool
    @State private var failureMessage: String?

    func body(content: Content) -> some View {
        content.overlay {
            if isPresented {
                // A18: 카카오톡 채팅 문의 연결
                MessageBoxAlertView(
                    message: "카카오톡 채팅 문의로 연결합니다.\n카카오톡을 열겠습니까?",
                    confirmTitle: "확인",
                    cancelTitle: "닫기",
                    onConfirm: {
                        isPresented = false
                        KakaoChannelChat.open {
                            failureMessage = "카카오톡을 열 수 없습니다.\n잠시 후 다시 시도해주세요."
                        }
                    },
                    onDismiss: { isPresented = false }
                )
            } else if let failureMessage {
                MessageBoxAlertView(
                    message: failureMessage,
                    onConfirm: { self.failureMessage = nil },
                    onDismiss: { self.failureMessage = nil }
                )
            }
        }
    }
}

extension View {
    /// 네비게이션 바 "문의하기" 탭 시 A18 얼럿 → 카카오톡 채널 채팅 연결
    func kakaoChannelChatAlert(isPresented: Binding<Bool>) -> some View {
        modifier(KakaoChannelChatAlertModifier(isPresented: isPresented))
    }
}
