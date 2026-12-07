//
//  CategoryMetaModels.swift
//  YOGHEE
//
//  카테고리 마스터 목록 (GET /api/meta/categories) - 필터 칩 선택지
//  - 로그인 없이 호출 가능
//  - YogaCodeHardcoded를 대체할 서버 기준 코드표. 현재는 수련 저장 목록(BM_MO_1) 필터, 홈 취향탐색 카테고리 이름·이미지에서 사용
//

import Foundation

// MARK: - 응답
struct CategoryMetaResponse: Codable {
    let code: Int
    let status: String
    let data: [CategoryMetaDTO]
}

// MARK: - 카테고리 마스터 항목 (CategoryMetaDto)
struct CategoryMetaDTO: Codable, Equatable {
    /// 카테고리 코드 (예: ashtanga)
    let code: String
    /// 카테고리 명 (예: 아쉬탕가)
    let name: String
    /// YOGA_TYPE / TRAINING_METHOD / TARGET
    let groupCode: String
    /// 카테고리 이미지 URL. 등록된 이미지가 없으면 null
    let imageUrl: String?
}

// MARK: - 필터 팝업 섹션
/// 카테고리 필터 팝업의 섹션 하나 (제목 + 칩 목록)
struct CategoryFilterSection: Identifiable, Equatable {
    let title: String
    let items: [CodeInfoDTO]

    var id: String { title }

    /// 앱 하드코딩 코드표 기준 섹션 (OC_MO_1 등 아직 메타 API로 바꾸지 않은 화면용)
    static let hardcoded: [CategoryFilterSection] = [
        CategoryFilterSection(title: "전문 수련 유형", items: YogaCodeHardcoded.types),
        CategoryFilterSection(title: "수련 태그 선택", items: YogaCodeHardcoded.categories),
        CategoryFilterSection(title: "이용 대상", items: YogaCodeHardcoded.targets)
    ]

    /// 서버 groupCode 기준으로 섹션 구성 (칩 순서는 서버 응답 순서)
    static func sections(from categories: [CategoryMetaDTO]) -> [CategoryFilterSection] {
        let groups: [(groupCode: String, title: String)] = [
            ("YOGA_TYPE", "전문 수련 유형"),
            ("TRAINING_METHOD", "수련 태그 선택"),
            ("TARGET", "이용 대상")
        ]
        return groups.compactMap { group in
            let items = categories
                .filter { $0.groupCode == group.groupCode }
                .map { CodeInfoDTO(id: $0.code.lowercased(), name: $0.name) }
            return items.isEmpty ? nil : CategoryFilterSection(title: group.title, items: items)
        }
    }
}

// MARK: - 메모리 캐시
/// 카테고리 목록은 자주 바뀌지 않으므로 앱 실행 중 한 번만 받아 재사용
@MainActor
final class CategoryMetaStore {
    static let shared = CategoryMetaStore()

    private var cached: [CategoryMetaDTO]?
    private var inFlight: Task<[CategoryMetaDTO], Error>?

    private init() {}

    func categories() async throws -> [CategoryMetaDTO] {
        if let cached { return cached }
        if let inFlight { return try await inFlight.value }

        let task = Task { try await APIService.shared.getMetaCategories() }
        inFlight = task
        defer { inFlight = nil }

        let result = try await task.value
        cached = result
        return result
    }
}
