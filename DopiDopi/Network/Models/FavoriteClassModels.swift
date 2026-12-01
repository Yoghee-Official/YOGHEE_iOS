//
//  FavoriteClassModels.swift
//  YOGHEE
//
//  수련 저장 목록(BM_MO_1) - 좋아요한 클래스 전체 목록 조회 (GET /api/my/favorite)
//

import Foundation

// MARK: - 응답
/// 정규·하루수련 구분 없이 하나의 목록으로 내려옴 (찜한 최신순, 같은 시각이면 클래스 ID 순)
/// 정규/하루 구분은 각 항목의 type으로 앱에서 처리
struct FavoriteClassListResponse: Codable {
    let code: Int
    let status: String
    let data: [FavoriteClassDTO]
}

// MARK: - 저장한 수련 (YogaClassDto 중 BM_MO_1에서 쓰는 필드만)
struct FavoriteClassDTO: Codable, Identifiable, Equatable {
    let classId: String
    let className: String?
    /// R: 정규수련, O: 하루수련
    let type: String?
    let thumbnail: String?
    let masterName: String?
    /// 요가 타입 코드 목록 (YOGA_TYPE)
    let yogaTypes: [String]?
    /// 수련 대상 코드 목록 (TARGET)
    let targets: [String]?
    /// 수련 방식 코드 목록 (TRAINING_METHOD)
    let trainingMethods: [String]?

    var id: String { classId }

    var isRegular: Bool { type == "R" }
    var isOneDay: Bool { type == "O" }

    /// 2a 카테고리 필터 비교용 (앱 코드표가 소문자라 소문자로 맞춤)
    var lowercasedCategoryCodes: Set<String> {
        Set(((yogaTypes ?? []) + (targets ?? []) + (trainingMethods ?? [])).map { $0.lowercased() })
    }
}
