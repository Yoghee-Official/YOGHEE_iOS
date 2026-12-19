//
//  LeaderPerformanceModels.swift
//  YOGHEE
//
//  PM_MO_1 성과보기 (GET /api/leader/performance) / 영수증 (GET /api/leader/performance/classes/{classId})
//

import Foundation

/// 매출 건수·금액
struct RevenueDTO: Codable, Equatable {
    var count: Int?
    var amount: Int?
}

/// 나의 수련 유닛 — 하루수련: 대표 이미지·수련명·지도자명 / 정규수련: 대표 이미지·수련원명·장소
struct ClassPerformanceDTO: Codable, Equatable, Identifiable {
    let classId: String
    let type: String?
    let className: String?
    let thumbnail: String?
    let leaderName: String?
    let centerName: String?
    let address: String?
    let count: Int?
    let amount: Int?

    var id: String { classId }
    var isRegular: Bool { type == "R" }
}

/// 성과보기 — 누적 매출(결제액 - 환불액)
struct LeaderPerformanceDTO: Codable, Equatable {
    let totalCount: Int?
    let totalAmount: Int?
    let oneDay: RevenueDTO?
    let regular: RevenueDTO?
    let classes: [ClassPerformanceDTO]?
}

/// 결제수단별 매출 (method=null이면 label=미확인)
struct PaymentMethodRevenueDTO: Codable, Equatable {
    let method: String?
    let label: String?
    let count: Int?
    let amount: Int?
}

/// 성과보기 영수증 — 수련별 월 매출과 예약·취소 인원
struct LeaderClassReceiptDTO: Codable, Equatable {
    let classId: String?
    let className: String?
    let type: String?
    let year: Int?
    let month: Int?
    let count: Int?
    let amount: Int?
    let paymentMethods: [PaymentMethodRevenueDTO]?
    let reservedCount: Int?
    let cancelledCount: Int?
}

extension Int {
    /// 1,234,567 형태
    var decimalString: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: self)) ?? "\(self)"
    }
}
