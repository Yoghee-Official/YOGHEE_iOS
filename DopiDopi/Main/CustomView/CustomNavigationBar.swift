//
//  CustomNavigationBar.swift
//  YOGHEE
//
//  Created by 0ofKim on 2/21/26.
//

import SwiftUI

// MARK: - View Modifier
struct CustomNavigationBarModifier: ViewModifier {
    let title: String
    let backgroundColor: Color
    /// 바와 아래 내용 사이 간격. nil이면 SwiftUI가 내용에 따라 정함(0 또는 8 등으로 달라질 수 있음)
    var contentSpacing: CGFloat?
    var trailingTitle: String?
    var onTrailingTap: (() -> Void)?
    @Environment(\.dismiss) var dismiss
    
    func body(content: Content) -> some View {
        content
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: contentSpacing) {
                HStack {
                    Button(action: { dismiss() }) {
                        Image("BackArrow")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 23.ratio(), height: 20.ratio())
                    }
                    .padding(.leading, 16.ratio())
                    
                    Spacer()
                    
                    Text(title)
                        .pretendardFont(.bold, size: 20)
                        .foregroundColor(.DarkBlack)
                    
                    Spacer()
                    
                    if let trailingTitle, let onTrailingTap {
                        Button(action: onTrailingTap) {
                            Text(trailingTitle)
                                .pretendardFont(.bold, size: 10)
                                .foregroundColor(.Info)
                        }
                        .buttonStyle(.plain)
                        .frame(minWidth: 24.ratio() + 16.ratio(), alignment: .trailing)
                        .padding(.trailing, 16.ratio())
                    } else {
                        Color.clear
                            .frame(width: 24.ratio() + 16.ratio(), height: 1)
                    }
                }
                .frame(height: 44)
                .background(backgroundColor)
            }
    }
}

// MARK: - View Extension
extension View {
    /// 커스텀 네비게이션 바를 적용합니다
    /// - Parameters:
    ///   - title: 네비게이션 바 타이틀
    ///   - backgroundColor: 배경색 (기본값: SandBeige)
    ///   - contentSpacing: 바와 내용 사이 간격 (기본값 nil: 시스템이 내용에 따라 결정)
    ///   - trailingTitle / onTrailingTap: 우측 액션 (예: 문의하기)
    func customNavigationBar(
        title: String,
        backgroundColor: Color = .SandBeige,
        contentSpacing: CGFloat? = nil,
        trailingTitle: String? = nil,
        onTrailingTap: (() -> Void)? = nil
    ) -> some View {
        modifier(CustomNavigationBarModifier(
            title: title,
            backgroundColor: backgroundColor,
            contentSpacing: contentSpacing,
            trailingTitle: trailingTitle,
            onTrailingTap: onTrailingTap
        ))
    }
}

#Preview {
    NavigationStack {
        ScrollView {
            VStack(spacing: 20) {
                Text("커스텀 네비게이션 바 미리보기")
                    .pretendardFont(.bold, size: 20)
                
                Text("뒤로가기 버튼을 눌러보세요")
                    .pretendardFont(.regular, size: 14)
            }
            .padding()
        }
        .background(Color.SandBeige)
        .customNavigationBar(title: "샘플 타이틀")
    }
}
