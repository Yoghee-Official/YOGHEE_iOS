//
//  ReviewListContainer.swift
//  YOGHEE
//
//  수련 기록 목록(PN_MO_1) - GET /api/review/{classId}
//

import SwiftUI

// MARK: - Visibility Tab

/// PN_MO_1 3a 공개 범위 탭
enum ReviewVisibilityTab: CaseIterable {
    case all
    case mine
    case leaderOnly

    var title: String {
        switch self {
        case .all: return "모든 기록"
        case .mine: return "나의 기록"
        case .leaderOnly: return "도피민 기록"
        }
    }

    /// 기록이 없을 때 방어문구 (모든 기록·나의 기록은 같은 문구)
    var emptyMessage: String {
        switch self {
        case .all, .mine: return "첫 수련 기록을 남겨보세요!"
        case .leaderOnly: return "아직 작성된 수련 기록이 없어요."
        }
    }
}

// MARK: - Intent

enum ReviewListIntent {
    case load
    /// 당겨서 새로고침 - 기존 목록을 유지한 채 다시 불러옴
    case refresh
    case selectTab(ReviewVisibilityTab)
    /// 로그인 상태가 바뀜 (내 기록·지도자 여부가 달라지므로 다시 불러옴)
    case authChanged
}

// MARK: - State

struct ReviewListState: Equatable {
    var list: ReviewListDTO?
    var selectedTab: ReviewVisibilityTab = .all
    /// 총 수련 기록 수 (전체 공개 기록만)
    var totalCount: Int = 0
    var isLoading: Bool = false
    /// 당겨서 새로고침 진행 중 (전체 화면 로딩 없이 기존 목록 유지)
    var isRefreshing: Bool = false
    var errorMessage: String? = nil

    /// 3a 노출할 탭: 도피민 기록은 이 수련의 지도자에게만 (서버가 leader 목록을 내려준 경우)
    var visibleTabs: [ReviewVisibilityTab] {
        ReviewVisibilityTab.allCases.filter { $0 != .leaderOnly || list?.leader != nil }
    }

    var reviews: [YogaReviewDTO] {
        switch selectedTab {
        case .all: return list?.all ?? []
        case .mine: return list?.my ?? []
        case .leaderOnly: return list?.leader ?? []
        }
    }
}

// MARK: - Container

@MainActor
class ReviewListContainer: ObservableObject {
    @Published private(set) var state = ReviewListState()

    let classId: String
    /// 이전 요청 응답이 늦게 도착해 덮어쓰지 않도록 요청 순번으로 구분
    private var requestSequence = 0

    init(classId: String, initialTotalCount: Int = 0) {
        self.classId = classId
        self.state.totalCount = initialTotalCount
    }

    func handleIntent(_ intent: ReviewListIntent) {
        switch intent {
        case .load, .authChanged:
            load()
        case .refresh:
            guard !state.isLoading, !state.isRefreshing else { return }
            load(isRefresh: true)
        case .selectTab(let tab):
            state.selectedTab = tab
        }
    }

    private func load(isRefresh: Bool = false) {
        if isRefresh {
            state.isRefreshing = true
        } else {
            state.isLoading = true
            state.list = nil
        }
        state.errorMessage = nil

        requestSequence += 1
        let sequence = requestSequence

        Task { @MainActor in
            do {
                let response = try await APIService.shared.getReviews(classId: classId)
                guard sequence == requestSequence else { return }
                state.list = response.data
                state.totalCount = response.data.totalCount
            } catch {
                guard sequence == requestSequence else { return }
                state.errorMessage = error.localizedDescription
            }
            if state.list != nil, !state.visibleTabs.contains(state.selectedTab) {
                state.selectedTab = .all
            }
            state.isLoading = false
            state.isRefreshing = false
        }
    }
}
