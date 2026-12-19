//
//  MainTabView.swift
//  YOGHEE
//
//  Created by 0ofKim on 8/3/25.
//

import SwiftUI

// MARK: - Main Tab Container
struct MainTabView: View {
    @State private var selectedTab: TabItem = .home
    @State private var previousTab: TabItem = .home
    @State private var homeNavigationPath = NavigationPath()
    @State private var mypageNavigationPath = NavigationPath()
    @State private var isTabBarHiddenByScroll = false
    @AppStorage("homeToggleCoachMarkDismissed") private var coachMarkDismissed = false

    // Explore 탭 진입 시 이전 탭을 기억하기 위한 커스텀 바인딩
    private var tabBinding: Binding<TabItem> {
        Binding(
            get: { selectedTab },
            set: { newTab in
                if newTab == .explore {
                    previousTab = selectedTab
                }
                selectedTab = newTab
            }
        )
    }

    var body: some View {
        ZStack {
            // 현재 선택된 탭의 뷰 표시
            allTabViews

            // Floating Tab Bar - 1뎁스에서만 표시
            VStack {
                Spacer()
                if shouldShowTabBar {
                    FloatingTabBar(selectedTab: tabBinding)
                        .padding(.horizontal, 15)
                        .padding(.bottom, 40)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.25), value: shouldShowTabBar)
        }
        // 탭바가 숨겨진 채로 다른 탭에 들어가지 않도록 탭이 바뀌면 다시 노출
        .onChange(of: selectedTab) { _, _ in
            isTabBarHiddenByScroll = false
        }
        // 페이지 연결 오류(ER_MO_2) 등에서 홈으로 돌아갈 때 사용
        .environment(\.navigateToHome, {
            homeNavigationPath = NavigationPath()
            mypageNavigationPath = NavigationPath()
            selectedTab = .home
        })
        .overlayPreferenceValue(ToggleAnchorKey.self) { anchor in
            if !coachMarkDismissed && selectedTab == .home, let anchor = anchor {
                GeometryReader { proxy in
                    HomeCoachMarkOverlay(
                        toggleFrame: proxy[anchor],
                        onDismiss: { coachMarkDismissed = true }
                    )
                }
            }
        }
    }
    
    // TabBar 표시 여부 결정 (1뎁스에서만 표시)
    private var shouldShowTabBar: Bool {
        // 스크롤로 숨김 상태면 무조건 숨김
        if isTabBarHiddenByScroll {
            return false
        }
        
        switch selectedTab {
        case .home:
            return homeNavigationPath.count == 0
        case .mypage:
            return mypageNavigationPath.count == 0
        case .content, .teatime:
            return true
        case .explore:
            return false // 지도 탭에서는 탭바 미노출
        }
    }
    
    //TODO: 너비를 탭 마다 독립적으로 가져갈지 고민해보기
    @ViewBuilder
    private var allTabViews: some View {
        HomeTabView(navigationPath: $homeNavigationPath, isTabBarHidden: $isTabBarHiddenByScroll, onNavigateToMyPage: {
                selectedTab = .mypage
            })
            .opacity(selectedTab == .home ? 1 : 0)
            .allowsHitTesting(selectedTab == .home)
        
        ContentTabView()
            .opacity(selectedTab == .content ? 1 : 0)
            .allowsHitTesting(selectedTab == .content)
        
        ExploreTabView(onBackTapped: {
            selectedTab = previousTab
        })
        .opacity(selectedTab == .explore ? 1 : 0)
        .allowsHitTesting(selectedTab == .explore)
        
        TeaTimeTabView()
            .opacity(selectedTab == .teatime ? 1 : 0)
            .allowsHitTesting(selectedTab == .teatime)
        
        MyPageTabView(
            navigationPath: $mypageNavigationPath,
            isTabBarHidden: $isTabBarHiddenByScroll,
            isSelected: selectedTab == .mypage,
            onNavigateToHome: {
                selectedTab = .home
            }
        )
        .environment(\.classRegisterPopToRoot, {
            selectedTab = .mypage
            mypageNavigationPath = NavigationPath()
        })
        .opacity(selectedTab == .mypage ? 1 : 0)
        .allowsHitTesting(selectedTab == .mypage)
    }
}

// MARK: - Floating Tab Bar
struct FloatingTabBar: View {
    @Binding var selectedTab: TabItem
    
    var body: some View {
        HStack(spacing: 5) {
            ForEach(TabItem.allCases, id: \.self) { tab in
                TabBarItem(tab: tab, isSelected: selectedTab == tab) {
                    // SB "하단 탭바" 공통: 클릭 시 햅틱
                    UISelectionFeedbackGenerator().selectionChanged()
                    selectedTab = tab
                    #if DEBUG
                    print("\(tab.title) 탭 클릭됨")
                    #endif
                }
            }
        }
        .padding(.horizontal, 23)
        .frame(height: 68)
        .background(
            RoundedRectangle(cornerRadius: 100)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.2), radius: 5, x: 0, y: 4)
        )
    }
}

// MARK: - Tab Item
enum TabItem: CaseIterable {
    case home
    case content
    case explore
    case teatime
    case mypage
    
    var title: String {
        switch self {
        case .home: return "홈"
        case .content: return "컨텐츠"
        case .explore: return "탐색"
        case .teatime: return "티타임"
        case .mypage: return "마이페이지"
        }
    }
    
    /// 탭 아이콘 에셋 이름 (선택: 검정 채움 "…Fill" / 미선택: 회색)
    func iconName(isSelected: Bool) -> String {
        let name: String
        switch self {
        case .home: name = "TabHome"
        case .content: name = "TabContent"
        case .explore: name = "TabExplore"
        case .teatime: name = "TabTeaTime"
        case .mypage: name = "TabMyPage"
        }
        return isSelected ? name + "Fill" : name
    }
}

// MARK: - Tab Bar Item
struct TabBarItem: View {
    let tab: TabItem
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            // 아이콘 에셋은 그림자와 위아래 위치까지 포함한 40x32 크기로, 탭바 상단에서 10pt 아래에 놓인다
            VStack(spacing: 2) {
                Image(tab.iconName(isSelected: isSelected))
                    .accessibilityHidden(true)
                
                Text(tab.title)
                    .pretendardFont(isSelected ? .semiBold : .medium, size: 10)
                    .tracking(-0.408)
                    .foregroundColor(.black)
                    .lineLimit(1)
                    .frame(height: 12)
            }
            .padding(.top, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    MainTabView()
}
