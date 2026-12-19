//
//  ClassRegisterContainer.swift
//  YOGHEE
//
//  Created by 0ofKim on 2/25/26.
//

import SwiftUI
import Foundation
import UIKit

// MARK: - Intent
enum ClassRegisterIntent {
    /// 운영 방식 선택 (oneDay, regular, season, workshop)
    case selectClassType(String)
    
    // Step 1: 수련 설명
    /// 수련 설명 업데이트 (제목, 설명)
    case updateExplanation(name: String, description: String)
    /// 특징(수련 장점) 토글 선택 (최대 3개)
    case toggleFeature(String)
    
    // Step 2: 유형 선택
    /// 전문 수련 유형 토글 (최대 13개)
    case toggleType(String)
    /// 수련 카테고리 토글 (최대 9개)
    case toggleCategory(String)
    /// 이용 대상 토글 (최대 7개)
    case toggleTarget(String)
    
    // Step 3: 수련 정보 (스케줄)
    /// 스케줄 추가
    case addSchedule(NewScheduleDTO)
    /// 스케줄 삭제
    case removeSchedule(String)
    
    // Step 4: 수련 장소
    /// 요가원(수련 장소) 선택
    case selectCenter(String?)
    
    // Step 5: 이미지 등록
    /// 수련원 이미지 추가 (최대 20장, 추가 시 isLoading: true)
    case addClassImages([Data])
    /// 특정 이미지 로딩 완료 (placeholder → 실제 이미지 표시)
    case setClassImageLoaded(String)
    /// Presigned 업로드 완료 시 imageUrl 저장
    case setClassImageUploaded(id: String, imageUrl: String)
    /// 수련원 이미지 삭제
    case removeClassImage(String)
    /// 수련원 이미지 순서 변경
    case reorderClassImages([String])
    
    // Step 6: 가격 설정
    /// 1회 수업 금액 (원)
    case setPricePerSession(String)
    /// 할인 적용 여부 (토글, default false)
    case setDiscountEnabled(Bool)
    /// 할인률 (%)
    case setDiscountRate(String)
    /// 할인 적용 기간 시작일 (등록 시 policy.discountStartDate로 전송)
    case setDiscountStartDate(Date?)
    /// 할인 적용 기간 종료일 (등록 시 policy.discountEndDate로 전송)
    case setDiscountEndDate(Date?)
    /// 환불 기준 행 수정 (피그마 기준 3칸 고정, id로 구분)
    case updateRefundRule(id: String, hoursBefore: Int, percent: Int)
    /// 예약 시 안내사항 (최대 3000자)
    case setReservationNotice(String)
    
    // 정규 수련: 휴무 정보
    /// 고정 휴무 있음 / 없음 (없으면 주간·공휴일 UI 숨김)
    case setRegularHasFixedHolidays(Bool)
    /// 주간 휴무 요일 토글 (1=월 … 7=일, 포함 시 해당 요일 휴무)
    case toggleRegularWeeklyOffWeekday(Int)
    /// 공휴일 휴무 칩 토글
    case toggleRegularPublicHolidayOff(String)
    /// 공휴일 전체 휴무 프리셋
    case applyRegularPublicHolidayPresetAll
}


// MARK: - State
struct ClassRegisterState: Equatable {
    /// 선택된 수련 타입 ID (oneDay, regular, season, workshop)
    var selectedClassTypeId: String?
    
    // Step 1: 수련 설명
    /// 클래스 이름 (API: name, 최대 22자)
    var name: String = ""
    /// 클래스 설명 (API: description, 최대 3000자)
    var description: String = ""
    /// 선택된 특징 ID (API: featureIds, 최대 3개)
    var featureIds: Set<String> = []
    
    /// 특징 목록 (YogaCodeHardcoded.features)
    var features: [CodeInfoDTO] = []
    var isLoadingCodeList: Bool = false
    var codeListError: String?

    // Step 2: 유형 선택
    /// 전문 수련 유형 목록 (YogaCodeHardcoded.types)
    var types: [CodeInfoDTO] = []
    /// 수련 카테고리 목록 (YogaCodeHardcoded.categories)
    var categories: [CodeInfoDTO] = []
    /// 이용 대상 목록 (YogaCodeHardcoded.targets)
    var targets: [CodeInfoDTO] = []
    /// 편의시설 목록 (YogaCodeHardcoded.amenities)
    var amenities: AmenityCodeListDTO?
    /// 선택된 전문 수련 유형 ID (최대 13개)
    var typeIds: Set<String> = []
    /// 선택된 수련 카테고리 ID (최대 9개)
    var categoryIds: Set<String> = []
    /// 선택된 이용 대상 ID (최대 7개)
    var targetIds: Set<String> = []
    
    // Step 3: 수련 정보 (스케줄)
    /// 등록된 스케줄 목록 (NewClassDto.schedules)
    var schedules: [NewScheduleDTO] = []
    
    // Step 4: 수련 장소
    /// 등록된 요가원 목록 (GET /api/center)
    var centers: [CenterBaseDTO] = []
    /// 선택된 요가원 ID (2b에서 선택 시 다음 단계 활성화)
    var selectedCenterId: String?
    var isLoadingCenters: Bool = false
    var centersError: String?
    
    // Step 5: 이미지 등록
    /// 수련원 이미지 (최대 20장, 드래그로 순서 변경)
    var classImages: [ClassRegisterImageItem] = []
    
    // Step 6: 가격 설정
    /// 1회 수업 금액 (원) - 입력 문자열
    var pricePerSession: String = ""
    /// 할인 적용 여부 (토글, default false)
    var isDiscountEnabled: Bool = false
    /// 할인률 (%)
    var discountRate: String = ""
    /// 할인 적용 기간 시작일 (등록 시 policy.discountStartDate로 전송)
    var discountStartDate: Date? = nil
    /// 할인 적용 기간 종료일 (등록 시 policy.discountEndDate로 전송)
    var discountEndDate: Date? = nil
    /// 환불 기준 3칸 고정 (수련 시작 N시간 전 N% 환불, 피그마 기준 default 24h/0%, 48h/50%, 72h/100%)
    var refundRules: [RefundRuleRow] = [
        RefundRuleRow(id: "refund_0", hoursBefore: 24, percent: 0),
        RefundRuleRow(id: "refund_1", hoursBefore: 48, percent: 50),
        RefundRuleRow(id: "refund_2", hoursBefore: 72, percent: 100)
    ]
    /// 예약 시 안내사항 (최대 3000자)
    var reservationNotice: String = ""
    
    // MARK: 정규 수련 — 휴무 정보
    /// true: 휴무일 있음(상세 선택 표시), false: 없음
    var regularHasFixedHolidays: Bool = true
    /// 1=월 … 7=일. 포함된 요일이 휴무
    var regularWeeklyOffWeekdays: Set<Int> = []
    /// 휴무로 지정한 공휴일 id (`RegularPublicHoliday.rawValue`)
    var regularPublicHolidayOffIds: Set<String> = RegularPublicHoliday.allHolidayIds

    // MARK: 개설한 수련 수정 (OC_MO_1 3c)
    /// 값이 있으면 등록 대신 PUT /api/class/{classId}로 수정
    var editingClassId: String? = nil
    /// 수정 모드에서 휴무 정보를 건드렸는지 (안 건드렸으면 보내지 않고 기존 값 유지)
    var didEditHolidayPolicy: Bool = false
    /// 화면 문구: 새로 만들 때 "등록", 개설한 수련을 고칠 때 "수정"
    var actionWord: String { editingClassId == nil ? "등록" : "수정" }
}

/// 개설한 수련 목록 3c 더보기 → 수정 / 복사
enum ClassRegisterPrefillMode {
    case edit
    /// 하루수련만 가능. 새 수련으로 등록되므로 scheduleId를 지우고 지난 일정은 제외
    case copy
}

// MARK: - Container
@MainActor
class ClassRegisterContainer: ObservableObject {
    @Published private(set) var state = ClassRegisterState()
    
    func handleIntent(_ intent: ClassRegisterIntent) {
        switch intent {
        case .selectClassType(let typeId):
            state.selectedClassTypeId = typeId
            
        case .updateExplanation(let name, let description):
            state.name = String(name.prefix(22))
            state.description = String(description.prefix(3000))
            
        case .toggleFeature(let featureId):
            if state.featureIds.contains(featureId) {
                state.featureIds.remove(featureId)
            } else if state.featureIds.count < 3 {
                state.featureIds.insert(featureId)
            }
            
        case .toggleType(let typeId):
            if state.typeIds.contains(typeId) {
                state.typeIds.remove(typeId)
            } else if state.typeIds.count < 13 {
                state.typeIds.insert(typeId)
            }
            
        case .toggleCategory(let categoryId):
            if state.categoryIds.contains(categoryId) {
                state.categoryIds.remove(categoryId)
            } else if state.categoryIds.count < 9 {
                state.categoryIds.insert(categoryId)
            }
            
        case .toggleTarget(let targetId):
            if state.targetIds.contains(targetId) {
                state.targetIds.remove(targetId)
            } else if state.targetIds.count < 7 {
                state.targetIds.insert(targetId)
            }
            
        case .addSchedule(let schedule):
            state.schedules.append(schedule)
            
        case .removeSchedule(let id):
            state.schedules.removeAll { $0.id == id }
            
        case .selectCenter(let centerId):
            state.selectedCenterId = centerId
            
        case .addClassImages(let dataList):
            var newImages = state.classImages
            for data in dataList where newImages.count < 20 {
                newImages.append(ClassRegisterImageItem(id: UUID().uuidString, imageData: data, isLoading: true))
            }
            objectWillChange.send()
            state.classImages = newImages
        case .setClassImageLoaded(let id):
            guard let index = state.classImages.firstIndex(where: { $0.id == id }) else { return }
            var updated = state.classImages[index]
            updated.isLoading = false
            state.classImages[index] = updated
            objectWillChange.send()
        case .setClassImageUploaded(let id, let imageUrl):
            guard let index = state.classImages.firstIndex(where: { $0.id == id }) else { return }
            var updated = state.classImages[index]
            updated.isLoading = false
            updated.imageUrl = imageUrl
            state.classImages[index] = updated
            objectWillChange.send()
        case .removeClassImage(let id):
            objectWillChange.send()
            state.classImages = state.classImages.filter { $0.id != id }
        case .reorderClassImages(let orderedIds):
            let orderMap = Dictionary(uniqueKeysWithValues: orderedIds.enumerated().map { ($1, $0) })
            objectWillChange.send()
            state.classImages = state.classImages.sorted { (orderMap[$0.id] ?? 0) < (orderMap[$1.id] ?? 0) }
        case .setPricePerSession(let value):
            objectWillChange.send()
            state.pricePerSession = value
        case .setDiscountEnabled(let value):
            objectWillChange.send()
            state.isDiscountEnabled = value
        case .setDiscountRate(let value):
            objectWillChange.send()
            state.discountRate = value
        case .setDiscountStartDate(let date):
            objectWillChange.send()
            state.discountStartDate = date
        case .setDiscountEndDate(let date):
            objectWillChange.send()
            state.discountEndDate = date
        case .updateRefundRule(let id, let hoursBefore, let percent):
            if let idx = state.refundRules.firstIndex(where: { $0.id == id }) {
                objectWillChange.send()
                state.refundRules[idx].hoursBefore = hoursBefore
                state.refundRules[idx].percent = percent
            }
        case .setReservationNotice(let value):
            objectWillChange.send()
            state.reservationNotice = String(value.prefix(3000))
            
        case .setRegularHasFixedHolidays(let value):
            objectWillChange.send()
            state.didEditHolidayPolicy = true
            state.regularHasFixedHolidays = value
            
        case .toggleRegularWeeklyOffWeekday(let weekday):
            guard (1...7).contains(weekday) else { return }
            objectWillChange.send()
            state.didEditHolidayPolicy = true
            if state.regularWeeklyOffWeekdays.contains(weekday) {
                state.regularWeeklyOffWeekdays.remove(weekday)
            } else {
                state.regularWeeklyOffWeekdays.insert(weekday)
            }
            
        case .toggleRegularPublicHolidayOff(let id):
            objectWillChange.send()
            state.didEditHolidayPolicy = true
            if state.regularPublicHolidayOffIds.contains(id) {
                state.regularPublicHolidayOffIds.remove(id)
            } else {
                state.regularPublicHolidayOffIds.insert(id)
            }
            
        case .applyRegularPublicHolidayPresetAll:
            objectWillChange.send()
            state.didEditHolidayPolicy = true
            state.regularPublicHolidayOffIds = RegularPublicHoliday.allHolidayIds
        }
    }
    
    /// 이미지 1장 Presigned 발급 → PUT 업로드 → imageUrl 저장
    func uploadClassImage(itemId: String, imageData: Data) async {
        guard let image = UIImage(data: imageData) else {
            handleIntent(.setClassImageLoaded(itemId))
            return
        }
        let width = Int(image.size.width * image.scale)
        let height = Int(image.size.height * image.scale)
        let fileSize = imageData.count
        let fileName = "\(UUID().uuidString).jpg"
        let contentType = "image/jpeg"
        let dto = ImageUploadDto(
            type: "class",
            files: [ImageUploadInfoDto(fileName: fileName, contentType: contentType, width: width, height: height, fileSize: fileSize)]
        )
        do {
            let response = try await APIService.shared.postImagePresign(body: dto)
            guard let first = response.files.first, let imageUrl = first.imageUrl else {
                handleIntent(.setClassImageLoaded(itemId))
                return
            }
            try await APIService.shared.uploadImageToPresignedUrl(data: imageData, presignedUrl: first.presignedUrl, contentType: first.contentType)
            await MainActor.run { handleIntent(.setClassImageUploaded(id: itemId, imageUrl: imageUrl)) }
        } catch {
            await MainActor.run { handleIntent(.setClassImageLoaded(itemId)) }
        }
    }
    
    /// 요가원 목록 로드 (GET /api/center)
    func loadCenterList() {
        state.isLoadingCenters = true
        state.centersError = nil
        
        Task {
            do {
                let list = try await APIService.shared.getCenterList()
                await MainActor.run {
                    self.state.centers = list
                    self.state.isLoadingCenters = false
                }
            } catch {
                await MainActor.run {
                    self.state.centersError = error.localizedDescription
                    self.state.centers = []
                    self.state.isLoadingCenters = false
                }
            }
        }
    }
    
    /// 코드 목록을 하드코딩 데이터로 로드 (구 GET /api/main/code 대체)
    func loadCodeList() {
        state.features   = YogaCodeHardcoded.features
        state.types      = YogaCodeHardcoded.types
        state.categories = YogaCodeHardcoded.categories
        state.targets    = YogaCodeHardcoded.targets
        state.amenities  = YogaCodeHardcoded.amenities
    }
    
    /// 할인 적용 기간 등 서버 전송용 날짜 포맷 (yyyy-MM-dd, /api/class PolicyDto.discountStartDate/discountEndDate 기준)
    private static let apiDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    /// state 기준으로 클래스 등록 요청 DTO 생성 후 POST /api/class 호출
    func registerClass() async throws -> ClassRegisterResponse {
        let s = state
        let isRegular = s.selectedClassTypeId == "regular"
        let classType: String = isRegular ? "R" : "O"

        // MARK: 스케줄 (2026-09-20 배포된 스웨거 스펙 반영)
        // 하루: 최상위 schedules에 dates 그대로 전송 (monthlySchedules는 nil)
        // 정규: 최상위 schedules는 보내지 않고, monthlySchedules([{year, month, schedules:[dayOfWeek...]}])로 전송
        //       (로컬에서는 여전히 "요일별 임시 날짜"로 dates에 저장해두고, 여기서 역산만 해서 dayOfWeek로 변환 — 화면 표시/중복 체크용 로컬 표현일 뿐 서버로는 안 나감.
        //        실제 월 구분은 각 스케줄의 practiceMonth("yyyy-MM", 2b 수련 달 드롭다운에서 태그됨)를 그대로 연/월로 묶어서 사용)
        let onedaySchedules: [ClassRegisterScheduleItemDto]? = isRegular ? nil : s.schedules.map {
            ClassRegisterScheduleItemDto(
                scheduleId: $0.scheduleId,
                dates: $0.dates,
                dayOfWeek: nil,
                startTime: $0.startTime.timeString,
                endTime: $0.endTime.timeString,
                minCapacity: $0.minCapacity,
                maxCapacity: $0.maxCapacity,
                name: $0.name,
                instructorName: $0.instructorNote.nilIfEmpty
            )
        }

        let monthlySchedules: [ClassRegisterMonthlyScheduleDto]? = {
            guard isRegular else { return nil }
            let cal = Calendar.current
            let dateFmt = DateFormatter(); dateFmt.dateFormat = "yyyy-MM-dd"
            let monthKeyFmt = DateFormatter()
            monthKeyFmt.locale = Locale(identifier: "en_US_POSIX")
            monthKeyFmt.dateFormat = "yyyy-MM"
            // practiceMonth가 비어있는 스케줄(이론상 없어야 함)은 방어적으로 이번 달로 취급
            let fallbackMonthKey = monthKeyFmt.string(from: Date())

            let grouped = Dictionary(grouping: s.schedules) { $0.practiceMonth ?? fallbackMonthKey }
            return grouped.compactMap { monthKey, scheds -> ClassRegisterMonthlyScheduleDto? in
                let comps = monthKey.split(separator: "-")
                guard comps.count == 2, let year = Int(comps[0]), let month = Int(comps[1]) else { return nil }
                let items = scheds.flatMap { sched -> [ClassRegisterScheduleItemDto] in
                    sched.dates.compactMap { dateStr -> ClassRegisterScheduleItemDto? in
                        guard let date = dateFmt.date(from: dateStr) else { return nil }
                        // Calendar weekday: 1=일,2=월...7=토 → App weekday: 1=월...7=일
                        let calWd = cal.component(.weekday, from: date)
                        let appWd = ((calWd - 2 + 7) % 7) + 1
                        return ClassRegisterScheduleItemDto(
                            // 수정 모드: 그 요일의 기존 scheduleId (새로 추가한 요일은 nil → 서버가 신규 생성)
                            scheduleId: sched.regularScheduleIds?[appWd] ?? sched.scheduleId,
                            dates: nil,
                            dayOfWeek: appWd,
                            startTime: sched.startTime.timeString,
                            endTime: sched.endTime.timeString,
                            minCapacity: sched.minCapacity,
                            maxCapacity: sched.maxCapacity,
                            name: sched.name,
                            instructorName: sched.instructorNote.nilIfEmpty
                        )
                    }
                }
                return ClassRegisterMonthlyScheduleDto(year: year, month: month, schedules: items)
            }.sorted { ($0.year, $0.month) < ($1.year, $1.month) }
        }()

        // MARK: 공통 — 이미지·환불
        let imageUrls = s.classImages.compactMap(\.imageUrl)
        let refundPolicies = s.refundRules.map {
            ClassRegisterRefundPolicyDto(hoursBeforeClass: $0.hoursBefore, refundRate: $0.percent)
        }

        // MARK: 공통 — 이름
        let registerName: String = {
            if isRegular {
                if let centerId = s.selectedCenterId,
                   let centerName = s.centers.first(where: { $0.centerId == centerId })?.name {
                    let trimmed = centerName.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty { return String(trimmed.prefix(22)) }
                }
                let desc = s.description.trimmingCharacters(in: .whitespacesAndNewlines)
                if !desc.isEmpty { return String(desc.prefix(22)) }
            }
            return s.name
        }()
        // MARK: 원데이 전용 — 가격·할인
        let onedayPrice     = Int(s.pricePerSession.replacingOccurrences(of: ",", with: "")) ?? 0
        let discountRate    = s.isDiscountEnabled ? Int(s.discountRate) : nil
        // 할인율 입력 시 서버에서 시작일/종료일 필수
        let discountStartDate = discountRate != nil ? s.discountStartDate.map(Self.apiDateFormatter.string(from:)) : nil
        let discountEndDate   = discountRate != nil ? s.discountEndDate.map(Self.apiDateFormatter.string(from:)) : nil

        // MARK: 정규 전용 — 휴무 정책
        let holidayPolicy: ClassRegisterHolidayPolicyDto? = {
            guard isRegular else { return nil }
            let isEditing = s.editingClassId != nil
            guard s.regularHasFixedHolidays else {
                // "휴무일이 없어요"로 수정: null은 기존 값 유지라 빈 배열로 지움
                return isEditing ? ClassRegisterHolidayPolicyDto(weeklyOffDays: [], publicHolidays: []) : nil
            }
            let weeklyOffDays = s.regularWeeklyOffWeekdays.isEmpty ? nil : Array(s.regularWeeklyOffWeekdays).sorted()
            let publicHolidays: [String]? = {
                guard !s.regularPublicHolidayOffIds.isEmpty else { return nil }
                let ids = s.regularPublicHolidayOffIds.flatMap { id -> [String] in
                    guard let holiday = RegularPublicHoliday(rawValue: id) else { return [] }
                    return holiday.apiValues
                }
                return ids.isEmpty ? nil : Array(Set(ids)).sorted()
            }()

            if isEditing {
                return ClassRegisterHolidayPolicyDto(weeklyOffDays: weeklyOffDays ?? [], publicHolidays: publicHolidays ?? [])
            }
            guard weeklyOffDays != nil || publicHolidays != nil else { return nil }
            return ClassRegisterHolidayPolicyDto(weeklyOffDays: weeklyOffDays, publicHolidays: publicHolidays)
        }()

        // MARK: 정규 top-level price: 스웨거상 "[하루수련 전용]. MVP 정규수련 요청에서는 무시"이므로 의미 없는 값이지만 필드 자체는 채워서 보냄
        let regularPrice = 0

        let body = ClassRegisterRequestDto(
            type:          classType,
            classId:       nil,
            name:          registerName,
            description:   s.description.nilIfEmpty,
            centerId:      s.selectedCenterId,
            featureCodes:  s.featureIds.isEmpty ? nil : Array(s.featureIds),
            schedules:     onedaySchedules,
            monthlySchedules: monthlySchedules,
            images:        imageUrls.isEmpty ? nil : imageUrls,
            price:         isRegular ? regularPrice : onedayPrice,
            yogaTypes:       s.typeIds.isEmpty ? nil : s.typeIds.sorted(),
            targets:         s.targetIds.isEmpty ? nil : s.targetIds.sorted(),
            trainingMethods: s.categoryIds.isEmpty ? nil : s.categoryIds.sorted(),
            policy:        ClassRegisterPolicyDto(
                discountRate:      isRegular ? nil : discountRate,
                discountStartDate: isRegular ? nil : discountStartDate,
                discountEndDate:   isRegular ? nil : discountEndDate,
                reservationNote:   s.reservationNotice.nilIfEmpty,
                refundPolicies:    refundPolicies.isEmpty ? nil : refundPolicies
            ),
            // 수정 모드: 휴무 정보를 건드리지 않았으면 보내지 않아 기존 값 유지
            holidayPolicy: (s.editingClassId != nil && !s.didEditHolidayPolicy) ? nil : holidayPolicy
        )
        if let editingClassId = s.editingClassId {
            try await APIService.shared.updateClass(classId: editingClassId, body: body)
            return ClassRegisterResponse(code: 200, status: "success", data: nil)
        }
        return try await APIService.shared.postRegisterClass(body: body)
    }

    // MARK: - 개설한 수련 수정·복사: 서버 값으로 등록 화면 상태 채우기

    /// GET /api/leader/classes/{classId}로 받은 수련을 등록 단계 상태로 변환
    /// - 이미지는 등록 화면이 Data로 그리므로 내려받아 imageUrl과 함께 넣음 (다시 업로드하지 않음)
    /// - 정규수련은 시간표가 등록된 달마다 다시 조회해 요일별 스케줄로 묶음
    func prefill(from edit: LeaderClassEditDTO, mode: ClassRegisterPrefillMode) async {
        let detail = edit.detail
        let isRegular = detail.type == "R"
        loadCodeList()
        loadCenterList()

        var s = state
        s.selectedClassTypeId = isRegular ? "regular" : "oneDay"
        s.editingClassId = mode == .edit ? detail.classId : nil
        s.didEditHolidayPolicy = false
        s.name = String(detail.name.prefix(22))
        s.description = String((detail.description ?? "").prefix(3000))
        s.featureIds = Set(detail.features.map(\.code).prefix(3))
        s.typeIds = Set(detail.yogaTypes.map(\.code))
        s.categoryIds = Set(detail.trainingMethods.map(\.code))
        s.targetIds = Set(detail.targets.map(\.code))
        s.selectedCenterId = detail.center?.centerId

        // 가격·할인·환불·안내사항
        if let price = edit.extras.originalPrice ?? detail.price {
            s.pricePerSession = String(price)
        }
        if let rate = detail.policy?.discountRate, rate > 0 {
            s.isDiscountEnabled = true
            s.discountRate = String(rate)
            s.discountStartDate = detail.policy?.discountStartDate.flatMap(Self.apiDateFormatter.date(from:))
            s.discountEndDate = detail.policy?.discountEndDate.flatMap(Self.apiDateFormatter.date(from:))
        } else {
            s.isDiscountEnabled = false
            s.discountRate = ""
        }
        if let refunds = detail.policy?.refundPolicies, !refunds.isEmpty {
            s.refundRules = s.refundRules.map { row in
                var updated = row
                if let match = refunds.first(where: { $0.hoursBeforeClass == row.hoursBefore }) {
                    updated.percent = match.refundRate
                }
                return updated
            }
        }
        s.reservationNotice = detail.policy?.reservationNote ?? ""

        // 휴무 정보 (정규수련, 요가원 단위)
        if isRegular, let policy = edit.extras.holidayPolicy {
            let publicHolidays = Set(policy.publicHolidays ?? [])
            s.regularWeeklyOffWeekdays = Set(policy.weeklyOffDays ?? [])
            s.regularPublicHolidayOffIds = Set(
                RegularPublicHoliday.allCases
                    .filter { !publicHolidays.isDisjoint(with: $0.apiValues) }
                    .map(\.rawValue)
            )
            s.regularHasFixedHolidays = !s.regularWeeklyOffWeekdays.isEmpty || !s.regularPublicHolidayOffIds.isEmpty
        }

        // 스케줄
        if isRegular {
            s.schedules = await regularSchedules(classId: detail.classId, first: edit, mode: mode)
        } else {
            s.schedules = onedaySchedules(detail.schedules, mode: mode)
        }

        // 이미지
        s.classImages = await downloadImages(detail.images)

        objectWillChange.send()
        let centers = state.centers
        state = s
        if !centers.isEmpty { state.centers = centers }
    }

    private static let scheduleDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static func localTime(_ string: String?) -> LocalTimeDTO? {
        guard let parts = string?.split(separator: ":"), parts.count >= 2,
              let hour = Int(parts[0]), let minute = Int(parts[1]) else { return nil }
        return LocalTimeDTO(hour: hour, minute: minute)
    }

    /// 하루수련: 회차 1개 = 날짜 1개. 복사 시 지난 날짜는 빼고 scheduleId를 지움
    private func onedaySchedules(_ schedules: [ScheduleInfo], mode: ClassRegisterPrefillMode) -> [NewScheduleDTO] {
        let today = Self.scheduleDateFormatter.string(from: Date())
        return schedules.compactMap { info -> NewScheduleDTO? in
            guard let start = Self.localTime(info.startTime), let end = Self.localTime(info.endTime),
                  let raw = info.specificDate else { return nil }
            let day = String(raw.prefix(10))
            if mode == .copy && day < today { return nil }
            return NewScheduleDTO(
                scheduleId: mode == .edit ? info.scheduleId : nil,
                localId: UUID().uuidString,
                dates: [day],
                startTime: start,
                endTime: end,
                minCapacity: info.minCapacity ?? 0,
                maxCapacity: info.maxCapacity ?? 0,
                name: info.content ?? "",
                instructorNote: info.instructorName ?? ""
            )
        }
    }

    /// 정규수련: 시간표가 있는 달마다 조회해, 같은 시간·이름·정원·강사의 요일을 한 스케줄로 묶음
    private func regularSchedules(classId: String, first: LeaderClassEditDTO, mode: ClassRegisterPrefillMode) async -> [NewScheduleDTO] {
        var months = (first.extras.scheduleMonths ?? []).map { ($0.year, $0.month) }
        let currentKey = (first.extras.scheduleYear, first.extras.scheduleMonth)
        if months.isEmpty, let y = currentKey.0, let m = currentKey.1 { months = [(y, m)] }

        var result: [NewScheduleDTO] = []
        for (year, month) in months {
            let infos: [ScheduleInfo]
            if year == currentKey.0 && month == currentKey.1 {
                infos = first.detail.schedules
            } else {
                infos = (try? await APIService.shared.getLeaderClassForEdit(classId: classId, year: year, month: month))?.detail.schedules ?? []
            }
            let monthKey = String(format: "%04d-%02d", year, month)
            struct Key: Hashable { let start: String; let end: String; let name: String; let min: Int; let max: Int; let instructor: String }
            var groups: [Key: Set<Int>] = [:]
            var idsByKey: [Key: [Int: String]] = [:]
            var order: [Key] = []
            for info in infos {
                guard let weekday = info.dayOfWeek, let start = info.startTime, let end = info.endTime else { continue }
                let key = Key(start: start, end: end, name: info.content ?? "", min: info.minCapacity ?? 0, max: info.maxCapacity ?? 0, instructor: info.instructorName ?? "")
                if groups[key] == nil { order.append(key) }
                groups[key, default: []].insert(weekday)
                if !info.scheduleId.isEmpty { idsByKey[key, default: [:]][weekday] = info.scheduleId }
            }
            for key in order {
                guard let weekdays = groups[key], let start = Self.localTime(key.start), let end = Self.localTime(key.end) else { continue }
                var schedule = NewScheduleDTO(
                    scheduleId: nil,
                    localId: UUID().uuidString,
                    dates: RegularScheduleDateHelper.anchorDates(for: weekdays),
                    startTime: start,
                    endTime: end,
                    minCapacity: key.min,
                    maxCapacity: key.max,
                    name: key.name,
                    instructorNote: key.instructor,
                    practiceMonth: monthKey
                )
                // PUT 스펙: 수정 시 상세조회에서 받은 scheduleId를 그대로 전달 (복사는 새로 생성)
                if mode == .edit { schedule.regularScheduleIds = idsByKey[key] }
                result.append(schedule)
            }
        }
        return result
    }

    private func downloadImages(_ urls: [String]) async -> [ClassRegisterImageItem] {
        var items: [ClassRegisterImageItem] = []
        for urlString in urls.prefix(20) {
            guard let url = URL(string: urlString),
                  let (data, _) = try? await URLSession.shared.data(from: url) else { continue }
            items.append(ClassRegisterImageItem(id: UUID().uuidString, imageData: data, isLoading: false, imageUrl: urlString))
        }
        return items
    }

    /// "결과보기" 버튼용: 아직 서버에 등록하지 않은 현재 입력 state를 그대로
    /// 수련 상세 화면(YogaClassDetailDTO) 모양으로 조립한다. 실제 등록 API는 호출하지 않음.
    /// 선택된 요가원이 있으면 GET /api/center/{centerId}로 위경도·보유물품을 함께 채운다
    /// (place 등록 화면에서 고른 물품/편의시설은 그 화면에만 남아있고 state에 저장되지 않으므로,
    /// 미리보기 시점에 서버에서 다시 조회해 정확한 값을 가져온다).
    ///
    /// 반환값의 `detail.schedules`는 (정규수련일 때) 참고용 기본값일 뿐이고, 실제로 미리보기 화면에서
    /// 달을 넘겨가며 보려면 `scheduleMonths`를 사용해야 한다 — 등록 화면(2b)과 동일하게 이번 달부터 +6개월까지
    /// 각 달의 스케줄을 미리 다 계산해뒀다 (데이터가 없는 달은 빈 배열). 실제 등록도 monthlySchedules로
    /// 달마다 분리 전송되므로(`registerClass()` 참고), 미리보기도 달별로 나눠서 보여줘야 등록 결과와 일치한다.
    /// 하루수련은 월 개념이 없어 `scheduleMonths`가 빈 배열로 온다.
    func buildPreviewDetail() async -> (detail: YogaClassDetailDTO, scheduleMonths: [(month: Date, schedules: [ScheduleInfo])]) {
        let s = state
        let isRegular = s.selectedClassTypeId == "regular"
        let classType: String = isRegular ? "R" : "O"

        // MARK: 이름/설명
        let previewName: String = {
            if isRegular {
                if let centerId = s.selectedCenterId,
                   let centerName = s.centers.first(where: { $0.centerId == centerId })?.name {
                    let trimmed = centerName.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty { return trimmed }
                }
            }
            return s.name.isEmpty ? "제목 미입력" : s.name
        }()

        // MARK: 스케줄 → ScheduleInfo (dates 배열을 날짜별 1개 항목으로 펼침)
        let dateFmt = DateFormatter(); dateFmt.dateFormat = "yyyy-MM-dd"
        let cal = Calendar.current
        func scheduleInfos(from source: [NewScheduleDTO]) -> [ScheduleInfo] {
            source.flatMap { sched -> [ScheduleInfo] in
                sched.dates.map { dateStr in
                    let dayOfWeek: Int? = {
                        guard isRegular, let date = dateFmt.date(from: dateStr) else { return nil }
                        let calWd = cal.component(.weekday, from: date)
                        return ((calWd - 2 + 7) % 7) + 1
                    }()
                    return ScheduleInfo(
                        scheduleId: sched.id,
                        dayOfWeek: dayOfWeek,
                        specificDate: isRegular ? nil : dateStr,
                        startTime: sched.startTime.timeString,
                        endTime: sched.endTime.timeString,
                        minCapacity: sched.minCapacity,
                        maxCapacity: sched.maxCapacity,
                        content: sched.name.nilIfEmpty
                    )
                }
            }
        }

        // 정규: 등록 화면(2b)과 동일한 "이번 달~+6개월" 범위로 달마다 나눠서 미리 계산
        let scheduleMonths: [(month: Date, schedules: [ScheduleInfo])] = isRegular
            ? PracticeMonthOption.selectableMonths().map { month in
                let key = PracticeMonthOption.keyFormatter.string(from: month)
                let matched = s.schedules.filter { $0.practiceMonth == key }
                return (month: month, schedules: scheduleInfos(from: matched))
            }
            : []
        let schedules: [ScheduleInfo] = isRegular ? (scheduleMonths.first?.schedules ?? []) : scheduleInfos(from: s.schedules)

        // MARK: 요가원 → CenterInfo (선택된 요가원이 있으면 상세 재조회로 위경도·물품 확보)
        let center: CenterInfo? = await {
            guard let centerId = s.selectedCenterId else { return nil }
            let base = s.centers.first(where: { $0.centerId == centerId })
            guard let detail = try? await APIService.shared.getCenterDetail(centerId: centerId) else {
                // 상세 조회 실패 시에도 목록에 있던 기본 정보로 최대한 표시
                guard let base else { return nil }
                return CenterInfo(
                    centerId: base.centerId, name: base.name, description: nil, thumbnail: nil,
                    fullAddress: base.address, roadAddress: nil, depth1: nil, depth2: nil, depth3: nil,
                    addressDetail: nil, latitude: base.latitude, longitude: base.longitude, amenities: []
                )
            }
            return CenterInfo(
                centerId: detail.centerId ?? centerId,
                name: detail.name ?? base?.name ?? "",
                description: detail.detailAddress,
                thumbnail: nil,
                fullAddress: detail.roadAddress ?? detail.jibunAddress ?? base?.address,
                roadAddress: detail.roadAddress,
                depth1: detail.sido,
                depth2: detail.sigungu,
                depth3: nil,
                addressDetail: detail.detailAddress,
                latitude: detail.latitude ?? base?.latitude,
                longitude: detail.longitude ?? base?.longitude,
                amenities: detail.amenityCodes ?? []
            )
        }()

        // MARK: 수강권 — 스웨거상 정규수련은 가격/수강권 필드 자체가 제외되므로(MVP) 하루수련만 채움
        let tickets: [TicketInfo] = isRegular
            ? []
            : [TicketInfo(
                ticketId: "preview-one-day",
                ticketType: "ONE_DAY",
                price: Int(s.pricePerSession.replacingOccurrences(of: ",", with: "")) ?? 0,
                validMonths: nil, weeklyCount: nil, totalSessions: nil
            )]

        func codeInfos(ids: Set<String>, in list: [CodeInfoDTO]) -> [CategoryInfo] {
            list.filter { ids.contains($0.id) }.map { CategoryInfo(code: $0.id, name: $0.name) }
        }
        let features: [FeatureInfo] = s.features.compactMap { code in
            guard s.featureIds.contains(code.id) else { return nil }
            return FeatureInfo(code: code.id, description: code.name)
        }

        let detail = YogaClassDetailDTO(
            classId: "preview",
            type: classType,
            name: previewName,
            description: s.description.nilIfEmpty,
            price: isRegular ? nil : (Int(s.pricePerSession.replacingOccurrences(of: ",", with: "")) ?? 0),
            // 정규수련 미리보기는 서버 상세와 동일하게 가격 대신 모집 상태 노출
            recruitStatus: isRegular ? "RECRUITING" : nil,
            recruitStatusLabel: isRegular ? "모집중" : nil,
            images: [],
            thumbnail: nil,
            features: features,
            favoriteCount: 0,
            isFavorite: false,
            reviewCount: 0,
            rating: 0,
            recentReviews: [],
            policy: nil,
            schedules: schedules,
            tickets: tickets,
            center: center,
            yogaTypes: codeInfos(ids: s.typeIds, in: s.types),
            trainingMethods: codeInfos(ids: s.categoryIds, in: s.categories),
            targets: codeInfos(ids: s.targetIds, in: s.targets),
            masterInfo: nil
        )
        return (detail: detail, scheduleMonths: scheduleMonths)
    }
}
