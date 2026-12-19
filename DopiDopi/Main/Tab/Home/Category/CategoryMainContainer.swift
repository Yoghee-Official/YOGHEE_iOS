//
//  CategoryMainContainer.swift
//  YOGHEE
//
//  Created by 0ofKim on 11/18/25.
//

import SwiftUI
import Foundation

// MARK: - Intent
enum CategoryMainIntent {
    case initialize(categoryId: String, classType: ClassType)
    case selectCategory(categoryId: String)
    case applyFilter(FilterOption)
    case selectClass(String)
    case toggleFavorite(classId: String)
    case toggleFilterSheet
    /// 수련 상세에서 돌아옴
    case clearSelectedClass
    case dismissLogin
    /// 당겨서 새로고침 - 기존 목록을 유지한 채 다시 불러옴
    case refresh
}

// MARK: - State
struct CategoryMainState: Equatable {
    var classes: [CategoryClassDTO] = []
    var selectedFilter: FilterOption = .recommended
    var selectedCategoryId: String = ""
    var isLoading: Bool = false
    /// 당겨서 새로고침 진행 중 (전체 화면 로딩 없이 기존 목록 유지)
    var isRefreshing: Bool = false
    /// 목록 로드 실패 시 노출할 연결 오류 화면 (404 CATEGORY_NOT_FOUND → 페이지 연결 오류)
    var connectionError: ConnectionErrorKind?
    var showFilterSheet: Bool = false
    /// 수련 상세(ClassDetail)로 이동할 classId
    var selectedClassId: String? = nil
    /// 비로그인 상태에서 찜을 누르면 로그인 화면 노출
    var showLoginSheet: Bool = false
}

// MARK: - Filter Option
enum FilterOption: String, CaseIterable {
    case recommended = "추천순"
    case favorites = "찜순"
    /// 서버 sort=review: 전체 공개 수련 기록이 많은 순
    case reviews = "기록 많은 순"
    case priceHigh = "높은 금액 순"
    case priceLow = "낮은 금액 순"

    var apiValue: String {
        switch self {
        case .recommended: return "recommend"
        case .favorites: return "favorite"
        case .reviews: return "review"
        case .priceHigh: return "expensive"
        case .priceLow: return "cheap"
        }
    }
}

// MARK: - Container
@MainActor
class CategoryMainContainer: ObservableObject {
    @Published private(set) var state = CategoryMainState()
    private var classType: ClassType = .regular
    
    func handleIntent(_ intent: CategoryMainIntent) {
        switch intent {
        case .initialize(let categoryId, let type):
            classType = type
            state.selectedCategoryId = categoryId
            loadClasses(categoryId: categoryId, sort: state.selectedFilter.apiValue)

        case .selectCategory(let categoryId):
            state.selectedCategoryId = categoryId
            loadClasses(categoryId: categoryId, sort: state.selectedFilter.apiValue)

        case .applyFilter(let filter):
            state.selectedFilter = filter
            loadClasses(categoryId: state.selectedCategoryId, sort: filter.apiValue)
            
        case .selectClass(let classId):
            state.selectedClassId = classId

        case .clearSelectedClass:
            state.selectedClassId = nil
            
        case .dismissLogin:
            state.showLoginSheet = false

        case .toggleFavorite(let classId):
            guard AuthManager.shared.isAuthenticated else {
                state.showLoginSheet = true
                return
            }
            // 먼저 화면에 반영하고, 서버 요청(POST /api/class/favorite)이 실패하면 원복
            toggleFavoriteLocally(classId: classId)
            Task {
                do {
                    try await APIService.shared.toggleClassFavorite(classId: classId)
                } catch {
                    self.toggleFavoriteLocally(classId: classId)
                    print("❌ 카테고리 수련 찜 처리 실패: \(error)")
                }
            }
            
        case .toggleFilterSheet:
            state.showFilterSheet.toggle()

        case .refresh:
            guard !state.isLoading, !state.isRefreshing else { return }
            loadClasses(categoryId: state.selectedCategoryId, sort: state.selectedFilter.apiValue, isRefresh: true)
        }
    }
    
    /// 찜 여부·찜 수를 화면에서 바로 뒤집음 (불변 업데이트)
    private func toggleFavoriteLocally(classId: String) {
        state.classes = state.classes.map { item in
            guard item.classId == classId else { return item }
            var updated = item
            updated.isFavorite.toggle()
            updated.favoriteCount = max(0, updated.favoriteCount + (updated.isFavorite ? 1 : -1))
            return updated
        }
    }

    private func loadClasses(categoryId: String, sort: String?, isRefresh: Bool = false) {
        if isRefresh {
            state.isRefreshing = true
        } else {
            state.isLoading = true
        }

        Task {
            do {
                let classes: [CategoryClassDTO]
                switch classType {
                case .regular:
                    classes = try await APIService.shared.getAddressClasses(regionCode: categoryId, sort: sort)
                case .oneDay:
                    classes = try await APIService.shared.getCategoryClasses(categoryCode: categoryId, sort: sort)
                }
                self.state.classes = classes
                self.state.connectionError = nil
                self.state.isLoading = false
                self.state.isRefreshing = false
                print("✅ 카테고리 클래스 로드 완료: \(classes.count)개")
            } catch {
                // 새로고침 실패 시 기존 목록이 있으면 그대로 유지하고, 없을 때만 오류 화면 노출
                if !isRefresh || self.state.classes.isEmpty {
                    self.state.connectionError = error.connectionErrorKind
                }
                self.state.isLoading = false
                self.state.isRefreshing = false
                print("❌ 카테고리 클래스 로드 실패: \(error)")
            }
        }
    }
}
