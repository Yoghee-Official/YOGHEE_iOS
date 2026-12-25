//
//  ClassDetailModels.swift
//  YOGHEE
//

import Foundation

// MARK: - Response
struct ClassDetailResponse: Codable {
    let code: Int
    let status: String
    let data: YogaClassDetailDTO
}

// MARK: - DTO
struct YogaClassDetailDTO: Codable {
    let classId: String
    let type: String
    let name: String
    let description: String?
    /// [하루수련 전용] 현재 결제 금액(원). 정규수련은 생략
    let price: Int?
    /// [하루수련 전용] 할인 전 금액(원)
    let originalPrice: Int?
    /// [하루수련 전용] 현재 할인율(%). 할인이 없으면 0
    let discountRate: Int?
    /// [정규수련 전용] 모집 상태 (RECRUITING). 하루수련은 생략
    let recruitStatus: String?
    /// [정규수련 전용] 모집 상태 문구 (예: 모집중). 가격 대신 노출
    let recruitStatusLabel: String?
    let images: [String]
    let thumbnail: String?
    /// 요가 타입 (YOGA_TYPE)
    let yogaTypes: [CategoryInfo]
    /// 수련 방식 (TRAINING_METHOD)
    let trainingMethods: [CategoryInfo]
    /// 수련 대상 (TARGET)
    let targets: [CategoryInfo]
    let features: [FeatureInfo]
    let favoriteCount: Int
    let isFavorite: Bool
    let reviewCount: Int
    /// v0.10.0 서버에서 삭제됨 (구버전 응답 호환용으로만 유지)
    let rating: Double?
    let recentReviews: [YogaReviewDTO]
    let policy: PolicyInfo?
    let schedules: [ScheduleInfo]
    let tickets: [TicketInfo]
    let center: CenterInfo?
    let masterInfo: MasterInfo?

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        classId       = try c.decode(String.self,          forKey: .classId)
        type          = try c.decode(String.self,          forKey: .type)
        name          = try c.decode(String.self,          forKey: .name)
        description   = try c.decodeIfPresent(String.self, forKey: .description)
        price         = try c.decodeIfPresent(Int.self,    forKey: .price)
        originalPrice = try c.decodeIfPresent(Int.self,    forKey: .originalPrice)
        discountRate  = try c.decodeIfPresent(Int.self,    forKey: .discountRate)
        recruitStatus      = try c.decodeIfPresent(String.self, forKey: .recruitStatus)
        recruitStatusLabel = try c.decodeIfPresent(String.self, forKey: .recruitStatusLabel)
        images        = try c.decodeIfPresent([String].self,       forKey: .images)        ?? []
        thumbnail     = try c.decodeIfPresent(String.self,         forKey: .thumbnail)
        yogaTypes       = try c.decodeCategoryCodes(forKey: .yogaTypes,       in: YogaCodeHardcoded.types)
        trainingMethods = try c.decodeCategoryCodes(forKey: .trainingMethods, in: YogaCodeHardcoded.categories)
        targets         = try c.decodeCategoryCodes(forKey: .targets,         in: YogaCodeHardcoded.targets)
        features      = try c.decodeIfPresent([FeatureInfo].self,  forKey: .features)      ?? []
        favoriteCount = try c.decode(Int.self,             forKey: .favoriteCount)
        isFavorite    = try c.decode(Bool.self,            forKey: .isFavorite)
        reviewCount   = try c.decode(Int.self,             forKey: .reviewCount)
        rating        = try c.decodeIfPresent(Double.self, forKey: .rating)
        recentReviews = try c.decodeIfPresent([YogaReviewDTO].self, forKey: .recentReviews) ?? []
        policy        = try c.decodeIfPresent(PolicyInfo.self,     forKey: .policy)
        schedules     = try c.decodeIfPresent([ScheduleInfo].self, forKey: .schedules)     ?? []
        tickets       = try c.decodeIfPresent([TicketInfo].self,   forKey: .tickets)       ?? []
        center        = try c.decodeIfPresent(CenterInfo.self,     forKey: .center)
        masterInfo    = try c.decodeIfPresent(MasterInfo.self,     forKey: .masterInfo)
    }

    init(classId: String, type: String, name: String, description: String?,
         price: Int?, originalPrice: Int? = nil, discountRate: Int? = nil,
         recruitStatus: String? = nil, recruitStatusLabel: String? = nil,
         images: [String], thumbnail: String?,
         features: [FeatureInfo],
         favoriteCount: Int, isFavorite: Bool, reviewCount: Int, rating: Double? = nil,
         recentReviews: [YogaReviewDTO], policy: PolicyInfo?,
         schedules: [ScheduleInfo], tickets: [TicketInfo], center: CenterInfo?,
         yogaTypes: [CategoryInfo] = [], trainingMethods: [CategoryInfo] = [], targets: [CategoryInfo] = [],
         masterInfo: MasterInfo? = nil) {
        self.classId        = classId
        self.type           = type
        self.name           = name
        self.description    = description
        self.price          = price
        self.originalPrice  = originalPrice
        self.discountRate   = discountRate
        self.recruitStatus      = recruitStatus
        self.recruitStatusLabel = recruitStatusLabel
        self.images         = images
        self.thumbnail      = thumbnail
        self.yogaTypes       = yogaTypes
        self.trainingMethods = trainingMethods
        self.targets         = targets
        self.features       = features
        self.favoriteCount  = favoriteCount
        self.isFavorite     = isFavorite
        self.reviewCount    = reviewCount
        self.rating         = rating
        self.recentReviews  = recentReviews
        self.policy         = policy
        self.schedules      = schedules
        self.tickets        = tickets
        self.center         = center
        self.masterInfo     = masterInfo
    }
}

struct CategoryInfo: Codable {
    let code: String
    let name: String
}

private extension KeyedDecodingContainer {
    /// 서버는 코드 문자열 배열(["vinyasa"])로 내려주므로 하드코딩 목록에서 이름을 찾아 CategoryInfo로 변환.
    /// 목록에 없는 코드는 코드 자체를 이름으로 사용. 과거 객체 배열([{code, name}]) 형태도 허용
    func decodeCategoryCodes(forKey key: Key, in list: [CodeInfoDTO]) throws -> [CategoryInfo] {
        if let codes = try? decodeIfPresent([String].self, forKey: key) {
            return codes.map { code in
                CategoryInfo(code: code, name: list.first { $0.id == code }?.name ?? code)
            }
        }
        return try decodeIfPresent([CategoryInfo].self, forKey: key) ?? []
    }
}

struct FeatureInfo: Codable {
    let code: String
    let description: String
}

struct ScheduleInfo: Codable {
    let scheduleId: String
    let dayOfWeek: Int?
    let specificDate: String?
    let startTime: String?
    let endTime: String?
    let minCapacity: Int?
    let maxCapacity: Int?
    let content: String?
    /// 해당 스케줄을 진행하는 강사명
    var instructorName: String? = nil
    /// 결제·예약에 사용하는 실제 수업 세션 ID
    var sessionId: String? = nil
    /// 남은 예약 가능 인원
    var remainingCapacity: Int? = nil
    /// 현재 사용자가 결제·예약할 수 있는지 (마감·이미 예약한 세션은 false)
    var bookable: Bool? = nil
}

struct TicketInfo: Codable {
    let ticketId: String
    let ticketType: String
    let price: Int
    let validMonths: Int?
    let weeklyCount: Int?
    let totalSessions: Int?
    /// 할인 전 금액(원). price는 할인이 적용된 현재 결제 금액
    var originalPrice: Int? = nil
}

struct CenterInfo: Codable {
    let centerId: String
    let name: String
    let description: String?
    let thumbnail: String?
    let fullAddress: String?
    let roadAddress: String?
    let depth1: String?
    let depth2: String?
    let depth3: String?
    let addressDetail: String?
    let latitude: Double?
    let longitude: Double?
    let amenities: [String]
}

struct MasterInfo: Codable {
    let nickname: String?
    let profileImage: String?
    let introduction: String?
    let career: Int?
    let certificate: String?
}

struct PolicyInfo: Codable {
    let discountPrice: Int?
    let discountRate: Int?
    /// 지도자 수정용 할인 시작일·종료일 (yyyy-MM-dd). 일반 상세 조회에서는 내려오지 않음
    var discountStartDate: String? = nil
    var discountEndDate: String? = nil
    let reservationNote: String?
    let refundPolicies: [RefundInfo]
}

struct RefundInfo: Codable {
    let hoursBeforeClass: Int
    let refundRate: Int
}

// MARK: - Review List
struct ReviewListResponse: Codable {
    let code: Int
    let status: String
    let data: ReviewListDTO
}

/// PN_MO_1 수련 기록 목록. 세 목록 모두 최신순이며 페이지 없이 전부 내려옴
struct ReviewListDTO: Codable, Equatable {
    /// 총 수련 기록 수 (전체 공개 기록만)
    let totalCount: Int
    /// 전체 공개 기록
    let all: [YogaReviewDTO]
    /// 이 수련에 내가 쓴 기록 전부. 비로그인이면 빈 배열
    let my: [YogaReviewDTO]
    /// 지도자만 보기 기록. 조회자가 이 수련의 지도자가 아니면 필드가 없음
    let leader: [YogaReviewDTO]?
}
