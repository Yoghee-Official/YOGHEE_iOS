//
//  SavedClassListContainer.swift
//  YOGHEE
//
//  요기니 마이페이지 > 찜한 수련/요가원 "목록 더보기" > 수련 저장 목록 (BM_MO_1)
//

import SwiftUI

// MARK: - Intent
enum SavedClassListIntent {
    /// 첫 진입 시에만 로딩 (상세에서 돌아올 때는 유지)
    case loadIfNeeded
    /// 당겨서 새로고침 - 기존 목록을 유지한 채 다시 불러옴
    case refresh
    /// 2a: 카테고리 필터 팝업
    case showCategoryFilter(Bool)
    case applyCategoryFilter(Set<String>)
    /// 2b: 전체 / 하루수련 / 정규수련
    case selectTab(OpenedClassTab)
    /// 3a: 북마크 버튼 → 제거 확인 얼럿(Alert_3) 노출
    case requestRemove(FavoriteClassDTO)
    case dismissRemove
    case confirmRemove
    case dismissAlert
}

// MARK: - State
struct SavedClassListState: Equatable {
    /// 찜한 수련 전체 (서버에서 찜한 최신순으로 내려옴)
    var classes: [FavoriteClassDTO] = []
    /// 탭·필터가 적용된 노출 목록 (필터 변경·로딩 시에만 다시 계산)
    var visibleClasses: [FavoriteClassDTO] = []
    var isLoading: Bool = false
    /// 당겨서 새로고침 진행 중 (전체 화면 로딩 없이 기존 목록 유지)
    var isRefreshing: Bool = false
    /// 첫 로딩 실패 시 노출할 연결 오류 화면
    var connectionError: ConnectionErrorKind? = nil

    var selectedTab: OpenedClassTab = .all
    /// 2a: 선택한 카테고리 코드 (소문자, /api/meta/categories 기준)
    var selectedCategoryCodes: Set<String> = []
    var showCategoryFilter: Bool = false
    /// 2a: 필터 팝업 칩 섹션 (/api/meta/categories)
    var categorySections: [CategoryFilterSection] = []
    /// 필터 버튼 탭 후 카테고리 목록을 기다리는 중 (로딩 표시)
    var isPreparingFilter: Bool = false

    var pendingRemove: FavoriteClassDTO? = nil
    /// 찜 해제 요청 중 (토글 API라 중복 요청 시 다시 찜되므로 막음)
    var isRemoving: Bool = false
    /// 제거 실패 등 안내 팝업 문구
    var alertMessage: String? = nil

    var isCategoryFilterActive: Bool { !selectedCategoryCodes.isEmpty }
}

// MARK: - Container
@MainActor
class SavedClassListContainer: ObservableObject {
    @Published private(set) var state = SavedClassListState()

    /// 저장 목록에서 제거되었을 때 (마이페이지 찜 모듈 새로고침용)
    var onFavoritesChanged: (() -> Void)?

    private var hasLoaded = false

    /// initialTab: 찜한 수련 더보기 → 하루수련, 찜한 요가원 더보기 → 정규수련
    init(initialTab: OpenedClassTab = .all) {
        state.selectedTab = initialTab
    }

    func handleIntent(_ intent: SavedClassListIntent) {
        switch intent {
        case .loadIfNeeded:
            guard !hasLoaded else { return }
            hasLoaded = true
            load()
            // 필터 팝업을 바로 열 수 있도록 미리 받아둠 (실패해도 팝업 열 때 다시 시도)
            Task { await loadCategorySections() }
        case .refresh:
            guard !state.isLoading, !state.isRefreshing else { return }
            load(isRefresh: true)
        case .showCategoryFilter(let isPresented):
            guard isPresented else {
                state.showCategoryFilter = false
                return
            }
            presentCategoryFilter()
        case .applyCategoryFilter(let codes):
            state.selectedCategoryCodes = codes
            state.showCategoryFilter = false
            applyFilters()
        case .selectTab(let tab):
            state.selectedTab = tab
            applyFilters()
        case .requestRemove(let item):
            guard !state.isRemoving else { return }
            state.pendingRemove = item
        case .dismissRemove:
            state.pendingRemove = nil
        case .confirmRemove:
            removePendingClass()
        case .dismissAlert:
            state.alertMessage = nil
        }
    }

    private func load(isRefresh: Bool = false) {
        if isRefresh {
            state.isRefreshing = true
        } else {
            state.isLoading = true
        }
        state.connectionError = nil

        Task { @MainActor in
            do {
                state.classes = try await APIService.shared.getFavoriteClasses()
                applyFilters()
            } catch {
                log("❌ 수련 저장 목록 로딩 에러: \(error)")
                // 새로고침 실패는 기존 목록 유지, 첫 로딩 실패만 연결 오류 화면 노출
                if !isRefresh {
                    state.connectionError = error.connectionErrorKind
                }
            }
            state.isLoading = false
            state.isRefreshing = false
        }
    }

    /// 카테고리 목록을 받은 뒤 필터 팝업 노출
    private func presentCategoryFilter() {
        guard !state.isPreparingFilter else { return }
        if !state.categorySections.isEmpty {
            state.showCategoryFilter = true
            return
        }
        state.isPreparingFilter = true
        Task { @MainActor in
            // 진입 시 받던 요청이 진행 중이면 끝날 때까지 기다림 (CategoryMetaStore가 같은 요청을 공유)
            await loadCategorySections()
            state.isPreparingFilter = false
            if state.categorySections.isEmpty {
                // 메타 API 실패 시에도 필터는 쓸 수 있도록 앱 코드표로 대체
                state.categorySections = CategoryFilterSection.hardcoded
            }
            state.showCategoryFilter = true
        }
    }

    private func loadCategorySections() async {
        guard state.categorySections.isEmpty else { return }
        do {
            let categories = try await CategoryMetaStore.shared.categories()
            state.categorySections = CategoryFilterSection.sections(from: categories)
        } catch {
            log("❌ 카테고리 목록 로딩 에러: \(error)")
        }
    }

    /// 2a 카테고리 / 2b 수련 유형을 함께 적용
    private func applyFilters() {
        let tab = state.selectedTab
        let categoryCodes = state.selectedCategoryCodes
        // 서버 정렬(찜한 최신순)을 유지한 채 걸러냄
        state.visibleClasses = state.classes.filter { item in
            let matchesTab: Bool
            switch tab {
            case .all: matchesTab = true
            case .oneDay: matchesTab = item.isOneDay
            case .regular: matchesTab = item.isRegular
            }
            // 선택한 카테고리 중 하나라도 포함된 수련 노출
            let matchesCategory = categoryCodes.isEmpty || !item.lowercasedCategoryCodes.isDisjoint(with: categoryCodes)
            return matchesTab && matchesCategory
        }
    }

    private func removePendingClass() {
        guard let item = state.pendingRemove, !state.isRemoving else { return }
        state.pendingRemove = nil
        state.isRemoving = true

        Task { @MainActor in
            do {
                // 찜 토글 API — 이미 찜한 수련이므로 호출하면 찜 해제됨
                try await APIService.shared.toggleClassFavorite(classId: item.classId)
                state.classes.removeAll { $0.classId == item.classId }
                applyFilters()
                onFavoritesChanged?()
            } catch {
                log("❌ 수련 저장 목록 제거 에러: \(error)")
                state.alertMessage = error.localizedDescription
            }
            state.isRemoving = false
        }
    }

    private func log(_ message: String) {
        #if DEBUG
        print(message)
        #endif
    }
}
