//
//  MyPageTabView.swift
//  YOGHEE
//
//  Created by 0ofKim on 9/23/25.
//

import SwiftUI
import SwiftUIIntrospect

struct MyPageTabView: View {
    @StateObject private var container = MyPageTabContainer()
    @ObservedObject private var authManager = AuthManager.shared
    @Binding var navigationPath: NavigationPath
    @Binding var isTabBarHidden: Bool
    let isSelected: Bool  // 탭이 선택되었는지 여부
    var onNavigateToHome: (() -> Void)? = nil  // 홈으로 이동하는 클로저
    
    var body: some View {
        NavigationStack(path: $navigationPath) {
            GeometryReader { geometry in
                ZStack(alignment: .top) {
                    // StatusBar 영역만 색상 변경 (role에 따라)
                    VStack(spacing: 0) {
                        (container.state.currentRole == .yogini ? Color.GheeYellow : Color.FlowBlue)
                            .frame(height: geometry.safeAreaInsets.top)
                        
                        Color.SandBeige
                    }
                    .ignoresSafeArea()
                    
                    // 메인 컨텐츠
                    ScrollView {
                        if container.state.isLoading {
                            // 화면 전체(geometry)를 채우는 로딩 화면
                            LoadingView()
                                .frame(width: geometry.size.width, height: geometry.size.height)
                        } else if let connectionError = container.state.connectionError {
                            // 탭 영역만 채움 — 다른 탭에 갔다가 돌아오면 다시 불러옴
                            ConnectionErrorView(kind: connectionError)
                                .frame(width: geometry.size.width, height: geometry.size.height)
                        } else {
                            LazyVStack(spacing: 20) {
                                ForEach(container.state.sections) { section in
                                    MyPageSectionView(
                                        section: section,
                                        container: container,
                                        onItemTap: { itemId, sectionId in
                                            container.handleIntent(.selectItem(itemId, sectionId))
                                        }
                                    )
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // 홈 탭과 동일: 아래로 스크롤하면 탭바를 숨기고, 위로 스크롤하면 다시 노출
                    .onScrollGeometryChange(for: ScrollPosition.self) { geometry in
                        ScrollPosition(
                            offset: geometry.contentOffset.y + geometry.contentInsets.top,
                            // containerSize는 상하 inset이 이미 빠진 높이
                            maxOffset: geometry.contentSize.height - geometry.containerSize.height
                        )
                    } action: { oldValue, newValue in
                        updateTabBar(from: oldValue, to: newValue)
                    }
                    .introspect(.scrollView, on: .iOS(.v18)) { scrollView in
                        scrollView.bounces = false
                    }
                }
            }
            .navigationDestination(for: MyPageNavigationDestination.self) { destination in
                switch destination {
                case .settings:
                    SettingsView()
                case .memberInfo:
                    MemberInfoView(onLogoutCompleted: {
                        // A10 확인: 로그아웃 후 마이 탭 스택을 비우고 홈 화면 노출
                        container.handleIntent(.didLogoutFromMemberInfo)
                        navigationPath = NavigationPath()
                        onNavigateToHome?()
                    }, onNavigateToWithdrawal: {
                        navigationPath.append(MyPageNavigationDestination.withdrawal)
                    })
                case .withdrawal:
                    WithdrawalView(onWithdrawalCompleted: {
                        // A11 확인: 회원 정보 삭제 후 마이 탭 스택을 비우고 로그인 화면 노출
                        navigationPath = NavigationPath()
                        container.handleIntent(.logout)
                    })
                case .messageBox:
                    MessageBoxView()
                case .classRegister:
                    ClassTypeRegisterView()
                case .licenseRegister:
                    LicenseRegisterView()
                case .centerManage:
                    CenterManageView()
                case .reservationHistory:
                    ReservationHistoryView(onCancelRequest: { reservation in
                        navigationPath.append(MyPageNavigationDestination.reservationCancel(reservation: reservation))
                    })
                case .reservationCancel(let reservation):
                    // 취소 완료 시 스스로 닫히며, 내역 보기는 다시 나타날 때(onAppear) 목록을 새로 불러옴
                    ReservationCancelView(reservation: reservation)
                case .openedClassList:
                    OpenedClassListView()
                case .savedClassList(let initialTab):
                    SavedClassListView(
                        initialTab: initialTab,
                        onClassTap: { classId in
                            navigationPath.append(MyPageNavigationDestination.classDetail(classId: classId))
                        },
                        onFavoritesChanged: {
                            // 마이페이지 찜한 수련/요가원 모듈에도 반영
                            container.handleIntent(.loadMyPageData)
                        }
                    )
                case .classDetail(let classId):
                    ClassDetailView(classId: classId)
                case .terms:
                    TermsView()
                case .policy(let policy):
                    PolicyWebView(policy: policy)
                case .faq(let role):
                    FaqView(role: role)
                case .inquiry:
                    InquiryView()
                case .memberLookup:
                    MemberLookupView()
                case .performance:
                    LeaderPerformanceView()
                case .leaderIntroduction:
                    LeaderIntroductionView(
                        introduction: container.state.myPageData?.leaderProfile?.introduction,
                        career: container.state.myPageData?.leaderProfile?.career,
                        certificates: container.state.myPageData?.leaderProfile?.certificates ?? [],
                        histories: container.state.myPageData?.leaderProfile?.histories ?? [],
                        practicePhotos: container.state.myPageData?.leaderProfile?.practicePhotos ?? [],
                        onSaved: { container.handleIntent(.loadMyPageData) }
                    )
                }
            }
            .onChange(of: container.state.navigationDestination) { _, newValue in
                if let destination = newValue {
                    navigationPath.append(destination)
                    // Intent를 통해 네비게이션 State 초기화
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        container.handleIntent(.clearNavigation)
                    }
                }
            }
        }
        .onChange(of: isSelected) { newValue in
            // 탭이 선택될 때만 로그인 체크
            if newValue {
                container.handleIntent(.checkLoginStatus)
            }
        }
        .sheet(isPresented: $container.showLoginSheet) {
            LoginView()
        }
        .onChange(of: container.showLoginSheet) { isPresented in
            // 로그인 창이 닫혔을 때 (로그인 안 했으면 홈으로 이동)
            // 로그인 성공 후 sheet가 닫힐 때도 실행 될 수 있기 때문에 안전하게 !container.state.isLoggedIn 추가 -> TODO: 굳이 필요 없는건지는 추후 확인 필요
            if !isPresented && !authManager.isAuthenticated && !container.state.isLoggedIn {
                onNavigateToHome?()
            }
        }
        .onChange(of: authManager.isAuthenticated) { newValue in
            // 로그인 완료 시 sheet 닫고 데이터 로딩
            if newValue && container.showLoginSheet {
                container.onLoginSuccess()
            }
        }
        .fullScreenCover(isPresented: $container.showProfileEditSheet) {
            ProfileEditView(
                currentProfileImage: container.state.myPageData?.userProfile?.profileImage,
                onApply: { selectedImage in
                    if let image = selectedImage {
                        container.handleIntent(.updateProfileImage(image))
                    }
                }
            )
        }
        .alert(
            container.profileImageErrorMessage ?? "",
            isPresented: Binding(
                get: { container.profileImageErrorMessage != nil },
                set: { if !$0 { container.profileImageErrorMessage = nil } }
            )
        ) {
            Button("확인", role: .cancel) {}
        }
        .overlay {
            if container.isUploadingProfileImage {
                ZStack {
                    Color.black.opacity(0.2).ignoresSafeArea()
                    LoadingView()
                }
            }
        }
        .overlay {
            // 지도자 토글 새로 진입 + 미인증 상태일 때 노출 (피그마 698-20054)
            if container.showLicensePrompt {
                LicenseCertificationAlertView(
                    onConfirm: {
                        container.showLicensePrompt = false
                        // 자격증 등록 화면은 네비게이션 스택 위에 push되고, 그 아래 깔리는 마이페이지 바닥 화면은
                        // 요기니로 되돌려둔다. 인증 완료 후 뒤로가기/닫기로 복귀했을 때 지도자 화면이 남지 않도록.
                        container.handleIntent(.switchRole(.yogini))
                        container.handleIntent(.selectDetailItem("지도자 인증"))
                    },
                    onDismiss: {
                        container.showLicensePrompt = false
                        container.handleIntent(.switchRole(.yogini))
                    }
                )
            }
        }
    }
}

// MARK: - 스크롤에 따른 탭바 노출
extension MyPageTabView {
    /// offset: 맨 위에서 아래로 스크롤한 거리, maxOffset: 스크롤할 수 있는 최대 거리
    private struct ScrollPosition: Equatable {
        let offset: CGFloat
        let maxOffset: CGFloat
    }

    private func updateTabBar(from oldValue: ScrollPosition, to newValue: ScrollPosition) {
        guard isSelected else { return }

        // 맨 위 (스크롤할 내용이 없거나 로딩으로 화면이 바뀐 경우 포함)
        if newValue.offset <= 1 {
            isTabBarHidden = false
            return
        }
        // 맨 아래 근처에서는 마지막 항목을 가리지 않도록 숨김 (홈 탭과 같은 80pt)
        if newValue.offset >= newValue.maxOffset - 80 {
            isTabBarHidden = true
            return
        }

        let delta = newValue.offset - oldValue.offset
        if abs(delta) > 0.5 {
            isTabBarHidden = delta > 0
        }
    }
}

// MARK: - Section View
struct MyPageSectionView: View {
    let section: MyPageSection
    let container: MyPageTabContainer
    let onItemTap: (String, String) -> Void  // itemId, sectionId
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // 헤더 (title이 있을 때만 표시)
            if !section.title.isEmpty {
                MyPageSectionHeaderView(
                    title: section.title,
                    titleType: section.titleType,
                    isYogini: Binding(
                        get: { container.state.currentRole == .yogini },
                        set: { isYogini in
                            let newRole: UserRole = isYogini ? .yogini : .instructor
                            container.handleIntent(.switchRole(newRole))
                        }
                    ),
                    onMoreButtonTap: {
                        container.handleIntent(.tapMoreButton(section.id))
                    }
                )
            }
            
            switch section {
            case .profile:
                // 요기니 프로필
                if let userProfile = container.state.myPageData?.userProfile {
                    UserProfileModuleView(
                        profileData: userProfile,
                        onProfileEditTap: {
                            container.handleIntent(.editProfile)
                        },
                        onSettingTap: {
                            container.handleIntent(.openSettings)
                        },
                        onNotificationTap: {
                            container.handleIntent(.openNotifications)
                        },
                        onLevelInfoTap: {
                            container.handleIntent(.viewLevelInfo)
                        },
                        onCategoryTap: {
                            container.handleIntent(.viewCategoryAnalysis)
                        }
                    )
                }
                // 지도자 프로필
                else if let leaderProfile = container.state.myPageData?.leaderProfile {
                    LeaderProfileModuleView(
                        profileData: leaderProfile,
                        onProfileEditTap: {
                            container.handleIntent(.editProfile)
                        },
                        onSettingTap: {
                            container.handleIntent(.openSettings)
                        },
                        onNotificationTap: {
                            container.handleIntent(.openNotifications)
                        },
                        onLevelInfoTap: {
                            // TODO: 지도자 자격증 상세 화면 이동
                            print("지도자 자격증 상세 클릭")
                        },
                        onCategoryTap: {
                            // TODO: 지도자 카테고리 분석 화면 이동
                            print("지도자 카테고리 분석 클릭")
                        },
                        onIntroductionEditTap: {
                            container.handleIntent(.openLeaderIntroduction)
                        }
                    )
                }
                
            case .weekClasses(let weekDay, let weekEnd):
                WeekClassesModuleView(
                    weekDay: weekDay,
                    weekEnd: weekEnd,
                    onItemTap: { itemId in onItemTap(itemId, section.id) }
                )
                
            case .todayClasses(let classes):
                // 지도자 전용 - 오늘의 수업
                TodayClassesModuleView(
                    classes: classes,
                    onItemTap: { itemId in onItemTap(itemId, section.id) }
                )
                
            case .memberLookup(let previews):
                // 지도자 전용 - 회원 조회 (TMP_MO_1 4a)
                MemberLookupModuleView(previews: previews) {
                    container.handleIntent(.tapMoreButton(section.id))
                }
                
            case .reservedClasses(let classes):
                ReservedClassesModuleView(
                    classes: classes,
                    onItemTap: { itemId in onItemTap(itemId, section.id) },
                    userRole: container.state.currentRole
                )
                
            case .favoriteClasses(let classes):
                FavoriteClassModuleView(
                    classes: classes,
                    onItemTap: { itemId in onItemTap(itemId, section.id) }
                )
                
            case .favoriteCenters(let centers):
                FavoriteCenterModuleView(
                    centers: centers,
                    onItemTap: { itemId in onItemTap(itemId, section.id) }
                )
                
            case .classRegisterBanner:
                ClassRegisterBannerView {
                    container.handleIntent(.openClassRegister)
                }
                
            case .detailContents:
                DetailContentsModuleView(isInstructor: container.state.currentRole == .instructor) { itemName in
                    container.handleIntent(.selectDetailItem(itemName))
                }
            }
        }
    }
}

#Preview {
    MyPageTabView(navigationPath: .constant(NavigationPath()), isTabBarHidden: .constant(false), isSelected: false, onNavigateToHome: nil)
}
