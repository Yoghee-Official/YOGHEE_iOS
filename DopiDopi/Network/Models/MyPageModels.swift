//
//  MyPageModels.swift
//  YOGHEE
//
//  Created by 0ofKim on 12/21/25.
//

import Foundation

// MARK: - User Role
enum UserRole: String, Codable, Equatable {
    case yogini      // 요기니
    case instructor  // 지도자
    
    var displayName: String {
        switch self {
        case .yogini: return "요기니"
        case .instructor: return "지도자"
        }
    }
}

// MARK: - MyPage Response
struct MyPageResponse: Codable {
    let code: Int
    let status: String
    let data: MyPageDataDTO
}

// MARK: - MyPage Data
struct MyPageDataDTO: Codable, Equatable {
    // 요기니 전용
    let userProfile: UserProfileDTO?
    let weekClasses: WeekClassDTO?
    let favoriteClasses: [ClassDTO]?
    let favoriteCenters: [CenterDTO]?
    
    // 지도자 전용
    let leaderProfile: LeaderProfileDTO?
    let todayClasses: [YogaClassScheduleDTO]?
    /// TMP_MO_1 4a 회원 조회: 예약한 회원 수 (취소 제외, 회원 기준)
    var memberCount: Int? = nil
    /// TMP_MO_1 4a 회원 조회: 예약한 회원 중 무작위 최대 2명. 없으면 빈 배열 (프로필·+ 버튼 미노출)
    var memberPreviews: [LeaderMemberPreviewDTO]? = nil
    
    // 공통
    let reservedClasses: [YogaClassScheduleDTO]?
}

// MARK: - User Profile (요기니)
struct UserProfileDTO: Codable, Equatable {
    let nickname: String?
    let profileImage: String?
    let totalClass: Int?
    let plannedClass: Int?
    let totalHour: String?
    let grade: String?
    let level: Int?
    let monthlyCategoryCount: Int?
    let monthlyCategory: String?
}

// MARK: - Leader Profile (지도자)
struct LeaderProfileDTO: Codable, Equatable {
    let nickname: String?
    let profileImage: String?
    let totalReview: Int?          // 총 리뷰 수
    let totalMyClass: Int?          // 총 수업 수
    let introduction: String?       // 소개
    var career: Int? = nil          // 경력 년수 (TP_MO_1 2b, 0~20)
    var histories: [String]? = nil      // 이력 (TP_MO_1 3c)
    var practicePhotos: [String]? = nil // 수련 사진 URL (TP_MO_1 3e, 최대 10장)
    let certificate: String?        // 대표 자격증 (승인됨)
    var certificates: [String]? = nil   // 자격증 목록 (TP_MO_1 3b, 직접 입력)
    let popularCategory: String?    // 인기 카테고리
    let reservedCount: Int?         // 예약 수
}

/// 지도자 마이페이지 "회원 조회" 모듈에 노출되는 회원 미리보기 (GET /api/my/leader > memberPreviews)
struct LeaderMemberPreviewDTO: Codable, Equatable, Identifiable {
    let userUuid: String
    let nickname: String?
    /// 프로필 이미지 URL. 없으면 null
    let profileImage: String?

    var id: String { userUuid }
}

struct WeekClassDTO: Codable, Equatable {
    let weekDay: [YogaClassScheduleDTO]?
    let weekEnd: [YogaClassScheduleDTO]?
}

struct YogaClassScheduleDTO: Codable, Equatable, Identifiable {
    let classId: String
    let className: String
    let day: String
    let dayOfWeek: Int
    let thumbnailUrl: String?
    let address: String?
    let attendance: Int
    let isPast: Bool
    /// 요가 타입 코드 목록 (YOGA_TYPE)
    var yogaTypes: [String]? = nil
    /// 수련 대상 코드 목록 (TARGET)
    var targets: [String]? = nil
    /// 수련 방식 코드 목록 (TRAINING_METHOD)
    var trainingMethods: [String]? = nil
    /// 실제 수업 세션 아이디. 출석체크(지도자용 세션 API)에 사용하며, 없으면 classId로 대체
    var sessionId: String? = nil
    /// 수련 타입 (R: 정규수련, O: 하루수련)
    var type: String? = nil
    /// 수업 시작 시간 (HH:mm, 예: "10:00")
    var startTime: String? = nil

    var id: String { sessionId ?? classId }

    /// 수련 날짜 (yyyy-MM-dd). day는 한국 시간 일시(예: 2026-12-28T00:00:00.000+09:00)로 내려와 앞 10자리가 날짜
    var dayString: String { String(day.prefix(10)) }

    /// 정규/하루 구분 표시 문구. 타입이 없거나 알 수 없으면 nil
    var typeLabel: String? {
        switch type {
        case "R": return "정규수련"
        case "O": return "하루수련"
        default: return nil
        }
    }
}

//struct FavoriteOneDayClassDTO: Codable, Equatable {
//    let classId: String
//    let className: String
//    let image: String
//    let masterId: String?
//    let masterName: String?
//    let review: Int?
//    let rating: Double?
//}
//
//struct FavoriteRegularClassDTO: Codable, Equatable {
//    let classId: String
//    let className: String
//    let image: String
//    let address: String?
//    let favoriteCount: Int?
//}

// MARK: - MyPage Section Type
enum MyPageSectionType: String {
    // 공통
    case profile
    case detailContents
    
    // 요기니 전용
    case weekClasses
    case favoriteClasses
    case favoriteCenters
    
    // 지도자 전용
    case todayClasses
    case memberLookup
    case classRegisterBanner
    
    // 공통 (의미가 다름: 요기니 = 예약한 수업, 지도자 = 예약된 수업)
    case reservedClasses
    
//    var displayName: String {
//        switch self {
//        case .profile: return "프로필"
//        case .weekClasses: return "이번주 참여 수련"
//        case .todayClasses: return "오늘 지도 수련 목록"
//        case .reservedClasses: return "예약 수련"
//        case .favoriteClasses: return "찜한 수련"
//        case .favoriteCenters: return "찜한 요가원"
//        case .classRegisterBanner: return "클래스 등록하기"
//        case .detailContents: return "세부 항목"
//        }
//    }
}

// MARK: - Section Configuration
struct MyPageSectionConfiguration {
    let role: UserRole
    
    /// Role별 노출되는 섹션들 (한눈에 관리!)
    var availableSections: [MyPageSectionType] {
        switch role {
        case .yogini:
            return [
                .profile,              // 요기니 프로필
                .weekClasses,          // 이번주 수련
                .reservedClasses,      // 예약한 수련
                .favoriteClasses,      // 찜한 수련
                .favoriteCenters,      // 찜한 요가원
                .detailContents        // 세부 항목
            ]
            
        case .instructor:
            return [
                .profile,              // 지도자 프로필
                .todayClasses,         // 오늘의 수업
                .memberLookup,         // 회원 조회 (TMP_MO_1 4a)
                .reservedClasses,      // 예약된 수업
                .classRegisterBanner,  // 클래스 등록하기 배너
                .detailContents        // 세부 항목
            ]
        }
    }
    
    /// 특정 섹션 타입이 현재 Role에서 보여져야 하는지 확인
    func isVisible(_ sectionType: MyPageSectionType) -> Bool {
        return availableSections.contains(sectionType)
    }
}

// MARK: - 자격증 인증 등록 API (POST /api/my/license)

/// 자격증 인증 등록 API 응답 (code, status, data). data는 안내 문구 문자열 ("자격증 인증 등록 요청 완료")
struct LicenseVerifyResponse: Codable {
    let code: Int
    let status: String
    let data: String?
}

/// 자격증 등록 화면 안내 목록 하드코딩 (추후 API 연동 필요 - YogaCodeHardcoded와 동일한 임시 방식)
enum LicenseCertificateHardcoded {
    static let supportedCertificates: [String] = [
        "AYUSH / YCB (Yoga Certification Board) - Level 1~4",
        "RYT (Registered Yoga Teacher) – Yoga Alliance USA - RYT 200 / 300 / 500",
        "RYT (Registered Yoga Teacher) – Yoga Alliance USA - E RYT 200 / 500",
        "대한요가협회",
        "한국요가협회",
        "한국요가학회",
        "요가명상협회",
        "한국생활요가협회",
        "대한생활체육회 요가지도자 자격증"
    ]
}

// MARK: - MyPage Section
enum MyPageSection: Identifiable {
    // 공통
    case profile
    case detailContents
    
    // 요기니 전용
    case weekClasses(weekDay: [YogaClassScheduleDTO]?, weekEnd: [YogaClassScheduleDTO]?)
    case favoriteClasses(items: [ClassDTO])
    case favoriteCenters(items: [CenterDTO])
    
    // 지도자 전용
    case todayClasses(items: [YogaClassScheduleDTO])
    /// 회원 조회 (TMP_MO_1 4a). 더보기 → SM_MO_1
    case memberLookup(previews: [LeaderMemberPreviewDTO])
    case classRegisterBanner
    
    // 공통 (의미가 다름)
    case reservedClasses(items: [YogaClassScheduleDTO])
    
    // Title 타입 정의
    enum TitleType {
        case toggle  // 지도자/요기니 토글
        case moreButton  // 목록 더보기 버튼
        case none  // 헤더 없음
    }
    
    var id: String {
        switch self {
        case .profile: return "profile"
        case .weekClasses: return "weekClasses"
        case .todayClasses: return "todayClasses"
        case .memberLookup: return "memberLookup"
        case .reservedClasses: return "reservedClasses"
        case .favoriteClasses: return "favoriteClasses"
        case .favoriteCenters: return "favoriteCenters"
        case .classRegisterBanner: return "classRegisterBanner"
        case .detailContents: return "detailContents"
        }
    }
    
    var title: String {
        switch self {
        case .profile: return ""
        case .weekClasses: return "이번주 참여 수련 목록"
        case .todayClasses: return "오늘 지도 수련 목록"
        case .memberLookup: return "회원 조회"
        case .reservedClasses: return "수련 미리보기"
        case .favoriteClasses: return "찜한 수련 목록"
        case .favoriteCenters: return "찜한 요가원 목록"
        case .classRegisterBanner: return ""
        case .detailContents: return "세부 항목"
        }
    }
    
    var titleType: TitleType {
        switch self {
        case .weekClasses, .todayClasses:
            return .toggle
        case .reservedClasses, .favoriteClasses, .favoriteCenters:
            return .moreButton
        case .profile, .memberLookup, .classRegisterBanner, .detailContents:
            return .none
        }
    }
    
    /// 각 Section의 타입 반환
    var sectionType: MyPageSectionType {
        switch self {
        case .profile: return .profile
        case .weekClasses: return .weekClasses
        case .todayClasses: return .todayClasses
        case .memberLookup: return .memberLookup
        case .reservedClasses: return .reservedClasses
        case .favoriteClasses: return .favoriteClasses
        case .favoriteCenters: return .favoriteCenters
        case .classRegisterBanner: return .classRegisterBanner
        case .detailContents: return .detailContents
        }
    }
}
