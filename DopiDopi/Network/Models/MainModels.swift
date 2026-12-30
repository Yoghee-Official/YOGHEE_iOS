//
//  MainModels.swift
//  YOGHEE
//
//  Created by 0ofKim on 10/12/25.
//

import Foundation

// MARK: - Class Type
enum ClassType: String, Codable, CaseIterable, Equatable {
    case oneDay = "O"
    case regular = "R"
    
    var toggleTitle: String {
        switch self {
        case .oneDay: return "하루수련"
        case .regular: return "정규수련"
        }
    }
    
    var moduleTitle: String {
        switch self {
        case .oneDay: return "취향탐색"
        case .regular: return "위치탐색"
        }
    }
}

// MARK: - Main Response
struct MainResponse: Codable {
    let code: Int
    let status: String
    let data: MainDataDTO
}

// MARK: - Main Data
struct MainDataDTO: Codable {
    let todayClass: TodayClassDTO
    let imageBanner: [MainBannerClassDTO]
    let interestedClass: [ClassDTO]?
    let interestedCenter: [CenterDTO]?
    let top10Class: [ClassDTO]?
    let top10Center: [CenterDTO]?
    let newReview: [YogaReviewDTO]
    /// API에서는 내려오지 않음. layoutOrder에만 yogaCategory 노출 여부가 내려오고,
    /// 모듈 데이터는 앱에 고정한 코드 순서 + 카테고리 메타 API(이름·이미지)로 구성.
    let yogaCategory: [CategoryDTO]?
    let layoutOrder: [LayoutDTO]
}

struct TodayClassDTO: Codable {
    let message: String
    let classId: String?
    let sessionId: String?
}

struct MainBannerClassDTO: Codable {
    let classId: String
    let className: String
    let description: String?
    let thumbnail: String
}

struct ClassDTO: Codable, Equatable {
    let classId: String
    let className: String
    let thumbnail: String?
    let masterId: String?
    let masterName: String?
    let rating: Double?
    let review: Int?
    /// 요가 타입 코드 목록 (YOGA_TYPE)
    var yogaTypes: [String]? = nil
    /// 수련 대상 코드 목록 (TARGET)
    var targets: [String]? = nil
    /// 수련 방식 코드 목록 (TRAINING_METHOD)
    var trainingMethods: [String]? = nil
}

struct CenterDTO: Codable, Equatable {
    /// 이동할 정규수련 ID. 개설된 정규수련이 없는 요가원은 서버가 내려주지 않음
    let classId: String?
    let centerId: String
    let address: String
    let name: String
    let thumbnail: String?
    let favoriteCount: Int
    let isFavorite: Bool

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        classId      = try c.decodeIfPresent(String.self, forKey: .classId)
        centerId     = try c.decode(String.self,  forKey: .centerId)
        address      = try c.decode(String.self,  forKey: .address)
        name         = try c.decode(String.self,  forKey: .name)
        thumbnail    = try c.decodeIfPresent(String.self, forKey: .thumbnail)
        favoriteCount = try c.decode(Int.self,    forKey: .favoriteCount)
        isFavorite   = try c.decode(Bool.self,    forKey: .isFavorite)
    }
}

struct YogaReviewDTO: Codable, Equatable {
    let reviewId: String
    let userUuid: String?
    let nickname: String?
    let userLevel: Int?
    let profileUrl: String?
    let thumbnail: String?
    let content: String?
    let rating: Double?
    let createdAt: String?
    /// 공개 범위 (PUBLIC: 전체 공개 / PRIVATE: 나만 보기 / LEADER(이전 값 INSTRUCTOR): 지도자만 보기)
    var visibility: String? = nil
    /// 공개 범위 문구 (수련 기록 카드 태그)
    var visibilityLabel: String? = nil
    /// 수련 기록 사진 URL 목록 (최대 5장, 수련 기록 목록·수련 상세에서만 채워짐)
    var images: [String]? = nil
}

struct CategoryDTO: Codable, Hashable {
    let categoryId: String
    let name: String
    /// 카테고리 이미지 URL (하루수련: /api/meta/categories의 imageUrl, 없으면 null)
    var imageUrl: String? = nil
}

struct LayoutDTO: Codable {
    let order: String
    let type: String
    let key: String
    let text: String?
}

// MARK: - Yoga Category 하드코딩 데이터 (layoutOrder에만 노출 제어)
enum YogaCategoryHardcoded {
    /// 취향탐색(하루수련) 카테고리 코드 노출 순서. 이름·이미지는 카테고리 메타 API에서 코드로 매핑
    static let oneDayCodes: [String] = [
        "unique_yoga",
        "relax",
        "power",
        "flow",
        "traditional_yoga"
    ]
    /// 취향탐색 헤더의 카테고리 설명 문구. 서버에 설명 필드가 없어 피그마 문구를 고정
    /// (릴렉스는 디자인 가이드 화면, 나머지는 같은 페이지에 적힌 문구 기준)
    static let oneDayDescriptions: [String: String] = [
        "relax": "릴렉스 요가는 몸과 호흡을 천천히 풀어내는\n시간으로 긴장을 내려놓고 회복에 집중합니다.",
        "power": "오늘은 조금 더 힘차게!\n근력과 지구력을 키우며 몸속 에너지를 깨워봐요.",
        "flow": "물 흐르듯 자연스럽게!\n호흡과 움직임을 연결하며 부드럽게 동작을 이어봐요.",
        "unique_yoga": "평범한 요가는 조금 심심하니까!\n색다른 도구와 방식으로 새로운 즐거움을 찾아봐요.",
        "traditional_yoga": "요가의 기본부터 차근차근!\n호흡과 자세에 집중하며 요가 본연의 매력을 알아가요."
    ]
    /// 위치탐색(정규수련)용 카테고리 (categoryId = API address code)
    static let regular: [CategoryDTO] = [
        CategoryDTO(categoryId: "seoul",       name: "서울"),
        CategoryDTO(categoryId: "gyeonggi",    name: "경기도"),
        CategoryDTO(categoryId: "gyeongsang",  name: "경상도"),
        CategoryDTO(categoryId: "gangwon",     name: "강원도"),
        CategoryDTO(categoryId: "jeolla",      name: "전라도"),
        CategoryDTO(categoryId: "chungcheong", name: "충청도"),
        CategoryDTO(categoryId: "jeju",        name: "제주도"),
        CategoryDTO(categoryId: "etc",         name: "기타")
    ]
    
    /// 하루수련은 고정 코드 순서대로 메타 API의 이름·이미지를 붙인다. 메타에 없는 코드는 제외
    static func items(for classType: ClassType, categoryMeta: [CategoryMetaDTO]) -> [CategoryDTO] {
        switch classType {
        case .oneDay:
            let metaByCode = Dictionary(
                categoryMeta.map { ($0.code.lowercased(), $0) },
                uniquingKeysWith: { first, _ in first }
            )
            return oneDayCodes.compactMap { code in
                guard let meta = metaByCode[code] else { return nil }
                return CategoryDTO(categoryId: code, name: meta.name, imageUrl: meta.imageUrl)
            }
        case .regular:
            return regular
        }
    }
}

// MARK: - Category Class Response
struct CategoryClassResponse: Codable {
    let code: Int
    let status: String
    let data: [CategoryClassDTO]
}

// MARK: - Home Section
enum HomeSection: Identifiable {
    case todayClass(title: String, items: TodayClassDTO)
    case imageBanner(title: String, items: [MainBannerClassDTO])
    case interestedClass(title: String, items: [ClassDTO])
    case interestedCenter(title: String, items: [CenterDTO])
    case top10Class(title: String, items: [ClassDTO])
    case top10Center(title: String, items: [CenterDTO])
    case newReview(title: String, items: [YogaReviewDTO])
    case yogaCategory(title: String, items: [CategoryDTO])
    
    var id: String {
        switch self {
        case .todayClass: return "todayClass"
        case .imageBanner: return "imageBanner"
        case .interestedClass: return "interestedClass"
        case .interestedCenter: return "interestedCenter"
        case .top10Class: return "top10Class"
        case .top10Center: return "top10Center"
        case .newReview: return "newReview"
        case .yogaCategory: return "yogaCategory"
        }
    }
    
    var title: String {
        switch self {
        case .todayClass(let title, _),
             .imageBanner(let title, _),
             .interestedClass(let title, _),
             .interestedCenter(let title, _),
             .top10Class(let title, _),
             .top10Center(let title, _),
             .newReview(let title, _),
             .yogaCategory(let title, _):
            return title
        }
    }
    
    /// API key로 HomeSection 생성. layoutOrder에 포함된 키만 섹션으로 생성하며,
    /// yogaCategory는 고정 코드 순서 + 카테고리 메타(하루수련) / 하드코딩 지역(정규수련)으로 노출.
    static func create(
        fromKey key: String,
        title: String,
        data: MainDataDTO,
        classType: ClassType,
        categoryMeta: [CategoryMetaDTO] = []
    ) -> HomeSection? {
        switch key {
        case "todayClass":
            return .todayClass(title: title, items: data.todayClass)
        case "imageBanner":
            guard !data.imageBanner.isEmpty else { return nil }
            return .imageBanner(title: title, items: data.imageBanner)
        case "interestedClass":
            guard let items = data.interestedClass, !items.isEmpty else { return nil }
            return .interestedClass(title: title, items: items)
        case "interestedCenter":
            guard let items = data.interestedCenter, !items.isEmpty else { return nil }
            return .interestedCenter(title: title, items: items)
        case "yogaCategory":
            // layoutOrder에 포함되면 노출. 매핑된 카테고리가 하나도 없으면(메타 조회 실패 등) 모듈 숨김
            let items = YogaCategoryHardcoded.items(for: classType, categoryMeta: categoryMeta)
            guard !items.isEmpty else { return nil }
            return .yogaCategory(title: title, items: items)
        case "top10Class":
            guard let items = data.top10Class, !items.isEmpty else { return nil }
            return .top10Class(title: title, items: items)
        case "top10Center":
            guard let items = data.top10Center, !items.isEmpty else { return nil }
            return .top10Center(title: title, items: items)
        case "newReview":
            guard !data.newReview.isEmpty else { return nil }
            return .newReview(title: title, items: data.newReview)
        default:
            return nil
        }
    }
}

// MARK: - App Version Response
struct AppVersionResponse: Codable {
    let code: Int
    let status: String
    let data: AppVersionData
}

struct AppVersionData: Codable {
    let platform: String
    let latestVersion: String
    let forceUpdateVersion: String?
}
