//
//  ReviewListContainer.swift
//  YOGHEE
//
//  수련 기록 목록(RV_MO_1) - GET /api/review/{classId}
//

import SwiftUI

// MARK: - Sort Option

enum ReviewSortOption: String, CaseIterable {
    case recent  = "recent"
    case oldest  = "oldest"

    var title: String {
        switch self {
        case .recent: return "최신순"
        case .oldest: return "오래된 순"
        }
    }
}

// MARK: - Visibility Tab

/// 공개 범위 탭. 서버 visibility 쿼리: 생략 = 전체, PRIVATE = 나만 보기, INSTRUCTOR = 지도자만 보기
enum ReviewVisibilityTab: CaseIterable {
    case all
    case privateOnly
    case instructorOnly

    var title: String {
        switch self {
        case .all: return "전체"
        case .privateOnly: return "나만 보기"
        case .instructorOnly: return "지도자만 보기"
        }
    }

    /// visibility 쿼리 값 (전체는 생략)
    var queryValue: String? {
        switch self {
        case .all: return nil
        case .privateOnly: return "PRIVATE"
        case .instructorOnly: return "INSTRUCTOR"
        }
    }

    /// 나만 보기·지도자만 보기는 로그인해야 볼 수 있음 (비로그인이면 로그인 화면 노출)
    var requiresLogin: Bool { self != .all }
}

// MARK: - Intent

enum ReviewListIntent {
    case load
    /// 당겨서 새로고침 - 기존 목록을 유지한 채 첫 페이지부터 다시 불러옴
    case refresh
    case loadNextPage
    case selectTab(ReviewVisibilityTab)
    /// 로그인 화면에서 로그인 완료 → 누르려던 탭으로 이동
    case loginSucceeded
    /// 로그인 화면이 로그인 없이 닫힘
    case loginDismissed
}

// MARK: - State

struct ReviewListState: Equatable {
    var reviews: [YogaReviewDTO] = []
    /// 시안에 정렬 UI가 없어 최신순 고정
    var sort: ReviewSortOption = .recent
    var selectedTab: ReviewVisibilityTab = .all
    /// 비로그인 상태에서 누른 탭 (로그인 완료 시 이동)
    var pendingTab: ReviewVisibilityTab? = nil
    var showLoginSheet: Bool = false
    var currentPage: Int = 0
    /// 총 수련 기록 수 (비공개 포함)
    var totalCount: Int = 0
    var hasNext: Bool = false
    var isLoading: Bool = false
    /// 당겨서 새로고침 진행 중 (전체 화면 로딩 없이 기존 목록 유지)
    var isRefreshing: Bool = false
    var isLoadingMore: Bool = false
    var errorMessage: String? = nil
}

// MARK: - Container

@MainActor
class ReviewListContainer: ObservableObject {
    @Published private(set) var state = ReviewListState()

    let classId: String
    /// 탭을 빠르게 바꿀 때 이전 요청 응답이 늦게 도착해 덮어쓰지 않도록 요청 순번으로 구분
    private var requestSequence = 0

    init(classId: String, initialTotalCount: Int = 0) {
        self.classId = classId
        self.state.totalCount = initialTotalCount
    }

    func handleIntent(_ intent: ReviewListIntent) {
        switch intent {
        case .load:
            load(reset: true)
        case .refresh:
            guard !state.isLoading, !state.isRefreshing else { return }
            load(reset: true, isRefresh: true)
        case .loadNextPage:
            guard state.hasNext, !state.isLoading, !state.isLoadingMore, !state.isRefreshing else { return }
            load(reset: false)
        case .selectTab(let tab):
            guard tab != state.selectedTab else { return }
            if tab.requiresLogin && !AuthManager.shared.isAuthenticated {
                state.pendingTab = tab
                state.showLoginSheet = true
                return
            }
            state.selectedTab = tab
            load(reset: true)
        case .loginSucceeded:
            state.showLoginSheet = false
            // 로그인하면 전체 탭에도 내가 쓴 기록이 포함되므로 선택 탭과 상관없이 다시 불러옴
            if let pendingTab = state.pendingTab {
                state.selectedTab = pendingTab
            }
            state.pendingTab = nil
            load(reset: true)
        case .loginDismissed:
            state.showLoginSheet = false
            state.pendingTab = nil
        }
    }

    private func load(reset: Bool, isRefresh: Bool = false) {
        if reset {
            if isRefresh {
                // 새로고침은 응답이 올 때까지 기존 목록을 그대로 보여줌
                state.isRefreshing = true
            } else {
                state.isLoading = true
                state.reviews = []
                state.hasNext = false
            }
            state.isLoadingMore = false
            state.currentPage = 0
        } else {
            state.isLoadingMore = true
        }
        state.errorMessage = nil

        requestSequence += 1
        let sequence = requestSequence
        let page = reset ? 0 : state.currentPage + 1
        let sort = state.sort.rawValue
        let visibility = state.selectedTab.queryValue

        Task { @MainActor in
            do {
                let response = try await APIService.shared.getReviews(
                    classId: classId,
                    page: page,
                    sort: sort,
                    visibility: visibility
                )
                guard sequence == requestSequence else { return }
                let dto = response.data
                if reset {
                    state.reviews = dto.reviews
                } else {
                    state.reviews += dto.reviews
                }
                state.currentPage  = dto.page
                state.totalCount   = dto.totalCount
                state.hasNext      = dto.hasNext
                state.isLoading    = false
                state.isRefreshing  = false
                state.isLoadingMore = false
            } catch {
                guard sequence == requestSequence else { return }
                state.errorMessage  = error.localizedDescription
                state.isLoading     = false
                state.isRefreshing  = false
                state.isLoadingMore = false
            }
        }
    }
}
