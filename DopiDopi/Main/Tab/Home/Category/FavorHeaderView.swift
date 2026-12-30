//
//  FavorHeaderView.swift
//  DopiDopi
//
//  취향탐색(하루수련) 상단 헤더의 로띠 배경 + 카테고리 설명 (피그마 FavorCategoryHeader(Long))
//  - 목록이 최상단일 때만 보이고, 스크롤한 만큼 접히며 사라짐. 다시 최상단으로 올리면 나타남
//  - 스크롤 위치는 FavorHeaderCollapse에 담아, 스크롤 중에 목록 전체가 다시 그려지지 않도록 함
//

import SwiftUI
import Lottie

// MARK: - 접힘 상태

@Observable
final class FavorHeaderCollapse {
    /// 펼쳤을 때 카테고리 탭 위에 추가되는 설명 영역 높이
    static let expandedHeight: CGFloat = 84

    /// 최상단에서 스크롤한 거리 (0 = 펼침, expandedHeight = 완전히 접힘)
    var distance: CGFloat = 0

    /// 0 = 펼침, 1 = 접힘
    var progress: Double { Double(distance / Self.expandedHeight) }

    /// 스크롤이 83.99…처럼 소수점 오차를 남기고 멈출 수 있어 여유를 둠
    var isCollapsed: Bool { distance >= Self.expandedHeight - 0.5 }
}

// MARK: - 로띠 배경

/// 상태바까지 포함한 화면 최상단에 깔리는 배경
struct FavorHeaderBackground: View {
    let collapse: FavorHeaderCollapse
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let animation = LottieAnimation.asset("FavorHeaderLottie")

    var body: some View {
        FavorHeaderLottie(animation: Self.animation, isPlaying: !reduceMotion && !collapse.isCollapsed)
            .equatable()
            .frame(width: 375.ratio(), height: 418.ratio())
            .opacity(1 - collapse.progress)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// 투명도만 바뀔 때 로띠 뷰가 갱신되지 않도록 분리
private struct FavorHeaderLottie: View, Equatable {
    let animation: LottieAnimation?
    let isPlaying: Bool

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.isPlaying == rhs.isPlaying
    }

    var body: some View {
        LottieView(animation: animation)
            .playbackMode(isPlaying
                ? .playing(.fromProgress(0, toProgress: 1, loopMode: .loop))
                : .paused(at: .progress(0)))
            .resizable()
    }
}

// MARK: - 카테고리 설명

struct FavorHeaderDescription: View {
    let text: String
    let collapse: FavorHeaderCollapse

    var body: some View {
        Text(text)
            .pretendardFont(.medium, size: 12)
            .tracking(-0.408)
            .foregroundColor(.DarkBlack)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
            // 카테고리 탭이 올라오며 겹치기 전에 먼저 사라지도록 배경보다 빠르게 흐려짐
            .opacity(max(0, 1 - collapse.progress * 2))
            .offset(y: -collapse.distance * 0.3)
            .allowsHitTesting(false)
            .accessibilityHidden(collapse.isCollapsed)
    }
}

// MARK: - 스크롤 연동

extension View {
    /// 카테고리 탭·필터를 접힌 정도에 맞춰 내려 보여줌. collapse가 nil이면 기존 헤더 그대로
    func favorHeaderOffset(_ collapse: FavorHeaderCollapse?) -> some View {
        modifier(FavorHeaderOffsetModifier(collapse: collapse))
    }

    /// 목록 ScrollView의 스크롤 위치로 헤더를 접고 펼침. pullToRefresh보다 바깥에 붙여야 아이콘이 헤더 아래에 나옴
    @ViewBuilder
    func collapsesFavorHeader(_ collapse: FavorHeaderCollapse?) -> some View {
        if let collapse {
            self
                .scrollTargetBehavior(FavorHeaderSnapBehavior())
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    let scrolled = geometry.contentOffset.y + geometry.contentInsets.top
                    return min(max(scrolled, 0), FavorHeaderCollapse.expandedHeight)
                } action: { _, distance in
                    collapse.distance = distance
                }
                .safeAreaPadding(.top, FavorHeaderCollapse.expandedHeight)
        } else {
            self
        }
    }
}

private struct FavorHeaderOffsetModifier: ViewModifier {
    let collapse: FavorHeaderCollapse?

    func body(content: Content) -> some View {
        content.offset(y: collapse.map { FavorHeaderCollapse.expandedHeight - $0.distance } ?? 0)
    }
}

/// 헤더가 어중간하게 접힌 채 멈추지 않도록 펼침/접힘 중 가까운 쪽으로 맞춤
private struct FavorHeaderSnapBehavior: ScrollTargetBehavior {
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let height = FavorHeaderCollapse.expandedHeight
        let y = target.rect.minY
        guard y > 0, y < height else { return }
        target.rect.origin.y = y < height / 2 ? 0 : height
    }
}
