//
//  APIService+MVP.swift
//  YOGHEE
//
//  MVP 1단계에서 새로 연결한 API 모음 (APIService+Auth.swift처럼 경로 문자열로 호출)
//

import Foundation
import Alamofire
import UIKit

extension APIService {

    // MARK: - 공통

    /// 로그인 필수 API용 Authorization 헤더
    func requiredAuthHeaders() async throws -> HTTPHeaders {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        return ["Authorization": "Bearer \(token)"]
    }

    /// 이미지 1장 업로드: Presigned URL 발급(POST /api/image/presign) → PUT 업로드 → imageUrl(전체 URL) 반환
    /// - type: profile, license, class, center, story, review, feed
    func uploadImage(_ image: UIImage, type: String, maxPixel: CGFloat = 1600) async throws -> String {
        let resized = image.resizedForUpload(maxPixel: maxPixel)
        guard let data = resized.jpegData(compressionQuality: 0.85) else { throw APIError.invalidResponse }
        let width = Int(resized.size.width * resized.scale)
        let height = Int(resized.size.height * resized.scale)
        let dto = ImageUploadDto(
            type: type,
            files: [ImageUploadInfoDto(
                fileName: "\(UUID().uuidString).jpg",
                contentType: "image/jpeg",
                width: width,
                height: height,
                fileSize: data.count
            )]
        )
        let response = try await postImagePresign(body: dto)
        guard let file = response.files.first, let imageUrl = file.imageUrl else { throw APIError.invalidResponse }
        try await uploadImageToPresignedUrl(data: data, presignedUrl: file.presignedUrl, contentType: file.contentType)
        return imageUrl
    }

    // MARK: - 프로필 (YMP_MO_1, AB_MO_1, CM_MO_1)

    /// 프로필 이미지 변경 (POST /api/my/profile). imageUrl은 presign 응답의 전체 URL
    func updateProfileImage(imageUrl: String) async throws {
        let parameters = try ImageUpdateDto(imageUrl: imageUrl).asDictionary()
        let _: APIEmptyResponse = try await post(endPoint: "/api/my/profile", parameters: parameters, headers: try await requiredAuthHeaders())
    }
}

// MARK: - 지도자 프로필 소개 (TP_MO_1)

extension APIService {
    /// 지도자 소개(최대 260자)·경력 년수(0~20)·자격증·이력·수련 사진 변경 (PUT /api/my/leader/introduction)
    /// 자격증·이력(한 줄 최대 500자)과 수련 사진(최대 10장, 전체 URL)은 보낸 목록으로 전체 교체됨
    func updateLeaderIntroduction(introduction: String, career: Int, certificates: [String], histories: [String], practicePhotos: [String]) async throws {
        let parameters: Parameters = [
            "introduction": introduction,
            "career": career,
            "certificates": certificates,
            "histories": histories,
            "practicePhotos": practicePhotos
        ]
        let _: APIEmptyResponse = try await put(endPoint: "/api/my/leader/introduction", parameters: parameters, headers: try await requiredAuthHeaders())
    }
}

// MARK: - 성과보기 (PM_MO_1)

extension APIService {
    /// 지도자 성과보기: 누적 매출, 하루·정규수련별 매출, 수련별 누적 매출
    func getLeaderPerformance() async throws -> LeaderPerformanceDTO {
        let response: NotificationAPIResponse<LeaderPerformanceDTO> = try await get(endPoint: "/api/leader/performance", parameters: nil, headers: try await requiredAuthHeaders())
        return response.data
    }

    /// 수련별 성과 영수증 (year·month 생략 시 이번 달)
    func getLeaderClassReceipt(classId: String, year: Int? = nil, month: Int? = nil) async throws -> LeaderClassReceiptDTO {
        var parameters: Parameters = [:]
        if let year { parameters["year"] = year }
        if let month { parameters["month"] = month }
        let response: NotificationAPIResponse<LeaderClassReceiptDTO> = try await get(
            endPoint: "/api/leader/performance/classes/\(classId)",
            parameters: parameters.isEmpty ? nil : parameters,
            headers: try await requiredAuthHeaders()
        )
        return response.data
    }
}

// MARK: - 수련 기록 작성 (RC_MO_1_popup)

/// 리뷰 작성 가능 항목 (GET /api/review/writable). MVP는 하루수련만 반환
struct WritableReviewDTO: Codable, Equatable {
    let classId: String?
    let className: String?
    let classType: String?
    let classThumbnail: String?
    let userTicketId: String?
    let sessionDate: String?
    let writableUntil: String?
    /// 이 수련에 남겨진 수련 기록 수 (비공개 포함, 1b 배지)
    let recordCount: Int?
}

extension APIService {
    func getWritableReviews() async throws -> [WritableReviewDTO] {
        let response: NotificationAPIResponse<[WritableReviewDTO]> = try await get(endPoint: "/api/review/writable", parameters: nil, headers: try await requiredAuthHeaders())
        return response.data
    }

    /// 수련 기록 작성 (POST /api/review). 별점·제목 없음, 사진은 presign(type=review) imageUrl 전체 URL
    func createReview(classId: String, userTicketId: String, content: String, visibility: String, imageUrls: [String]) async throws {
        var parameters: Parameters = [
            "classId": classId,
            "userTicketId": userTicketId,
            "content": content,
            "visibility": visibility
        ]
        if !imageUrls.isEmpty { parameters["imageUrls"] = imageUrls }
        let _: APIEmptyResponse = try await post(endPoint: "/api/review", parameters: parameters, headers: try await requiredAuthHeaders())
    }
}

// MARK: - 개설한 수련 공지 (OC_MO_1_popup)

extension APIService {
    /// 수련별 월간 회차 (year·month 생략 시 이번 달)
    func getLeaderClassSessions(classId: String, year: Int, month: Int) async throws -> [LeaderNoticeSessionDTO] {
        let response: NotificationAPIResponse<[LeaderNoticeSessionDTO]> = try await get(
            endPoint: "/api/leader/classes/\(classId)/sessions",
            parameters: ["year": year, "month": month],
            headers: try await requiredAuthHeaders()
        )
        return response.data
    }

    /// 지도자 공지 발송. sessionIds가 비면 수련 전체 신청자 대상, 제목은 서버가 생성
    func sendLeaderNotice(classId: String, content: String, sessionIds: [String]) async throws {
        var parameters: Parameters = ["classId": classId, "content": content]
        if !sessionIds.isEmpty { parameters["sessionIds"] = sessionIds }
        let _: APIEmptyResponse = try await post(endPoint: "/api/leader/notifications", parameters: parameters, headers: try await requiredAuthHeaders())
    }
}

// MARK: - 개설한 수련 수정·복사 (OC_MO_1 3c)

/// GET /api/leader/classes/{classId}: 수련 상세 + 지도자 수정용 값(할인 전 금액, 시간표 등록 월)
struct LeaderClassEditDTO: Codable {
    struct Extras: Codable {
        struct ScheduleMonth: Codable { let year: Int; let month: Int }
        let originalPrice: Int?
        let scheduleYear: Int?
        let scheduleMonth: Int?
        let scheduleMonths: [ScheduleMonth]?
        /// [정규수련] 요가원 휴무 정책
        let holidayPolicy: ClassRegisterHolidayPolicyDto?
    }

    let detail: YogaClassDetailDTO
    let extras: Extras

    init(from decoder: Decoder) throws {
        detail = try YogaClassDetailDTO(from: decoder)
        extras = try Extras(from: decoder)
    }

    func encode(to encoder: Encoder) throws {
        try detail.encode(to: encoder)
    }
}

extension APIService {
    /// 지도자용 수련 관리 상세 (정규수련은 year·month 생략 시 이번 달 시간표)
    func getLeaderClassForEdit(classId: String, year: Int? = nil, month: Int? = nil) async throws -> LeaderClassEditDTO {
        var parameters: Parameters = [:]
        if let year { parameters["scheduleYear"] = year }
        if let month { parameters["scheduleMonth"] = month }
        let response: NotificationAPIResponse<LeaderClassEditDTO> = try await get(
            endPoint: "/api/leader/classes/\(classId)",
            parameters: parameters.isEmpty ? nil : parameters,
            headers: try await requiredAuthHeaders()
        )
        return response.data
    }

    /// 수련 수정 (PUT /api/class/{classId}). null 필드는 기존 값 유지, type은 변경 불가
    /// 수련 장소(centerId)는 하루수련만 변경 가능 (정규수련은 400 CLASS_CENTER_CHANGE_NOT_ALLOWED)
    func updateClass(classId: String, body: ClassRegisterRequestDto) async throws {
        var parameters = try body.asDictionary()
        // 변경 불가 필드는 보내지 않음 (null·누락 필드는 서버가 기존 값 유지)
        parameters.removeValue(forKey: "type")
        if body.type == "R" {
            parameters.removeValue(forKey: "centerId")
        }
        let _: APIEmptyResponse = try await put(endPoint: "/api/class/\(classId)", parameters: parameters, headers: try await requiredAuthHeaders())
    }
}

// MARK: - 상담 예약 (CD_MO_2_popup)

extension APIService {
    /// 정규수련 상담 예약 (POST /api/consultations)
    /// - 처음엔 classId만 보내고, 400 CONSULTATION_PHONE_REQUIRED / CONSULTATION_CONSENT_REQUIRED면
    ///   전화번호 + privacyConsent=true로 다시 호출 (phoneNo를 보내면 회원정보 전화번호도 바뀜)
    func requestConsultation(classId: String, phoneNo: String?, privacyConsent: Bool?) async throws {
        var parameters: Parameters = ["classId": classId]
        if let phoneNo { parameters["phoneNo"] = phoneNo }
        if let privacyConsent { parameters["privacyConsent"] = privacyConsent }
        let _: APIEmptyResponse = try await post(endPoint: "/api/consultations", parameters: parameters, headers: try await requiredAuthHeaders())
    }
}

// MARK: - Helpers

extension Encodable {
    /// JSON 바디로 보낼 Parameters 변환
    func asDictionary() throws -> Parameters {
        let data = try JSONEncoder().encode(self)
        return (try JSONSerialization.jsonObject(with: data) as? Parameters) ?? [:]
    }
}

extension UIImage {
    /// 긴 변이 maxPixel(px)을 넘으면 비율 유지하며 줄임 (업로드 용량 절감)
    func resizedForUpload(maxPixel: CGFloat) -> UIImage {
        let pixelWidth = size.width * scale
        let pixelHeight = size.height * scale
        let longest = max(pixelWidth, pixelHeight)
        guard longest > maxPixel else { return self }
        let ratio = maxPixel / longest
        let target = CGSize(width: floor(pixelWidth * ratio), height: floor(pixelHeight * ratio))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
