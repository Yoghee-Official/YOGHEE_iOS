//
//  OnedayReservationContainer.swift
//  YOGHEE
//
//  하루수련 예약 흐름 (CD_MO_1 하단 "예약하기" → CD_MO_1_option1 → CD_MO_1_option2)
//  1. 날짜 → 수련 시간(세션) → 인원수 선택 (option1)
//  2. 선택 내용·금액·환불정책 미리보기 (option2)
//  3. "계속" → 결제(CO_MO_1)에 ticketId·sessionId·attendeeCount 전달
//

import SwiftUI

// MARK: - 결제로 넘길 값 (POST /api/payment/sessions)
struct OnedayReservationSelection: Equatable {
    let ticketId: String
    let sessionId: String
    let attendeeCount: Int
}

// MARK: - Intent
enum OnedayReservationIntent {
    /// 하단바 "예약하기" 탭
    case start(detail: YogaClassDetailDTO)
    /// option1 1a 이전/다음 달 (-1 / +1)
    case moveMonth(Int)
    /// option1 1a 날짜 (yyyy-MM-dd)
    case selectDate(String)
    /// option1 1b 수련 유닛
    case selectSession(String)
    /// option1 1c 인원수
    case increaseAttendee
    case decreaseAttendee
    /// option1 2b 계속
    case showPreview
    /// option2 2a 이전
    case backToOption
    /// option1 2a 닫기 · 바텀시트 내리기
    case dismiss
}

// MARK: - 표시 월
struct ReservationMonth: Equatable {
    let year: Int
    let month: Int

    static var current: ReservationMonth {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: Date())
        return ReservationMonth(year: parts.year ?? 0, month: parts.month ?? 1)
    }

    /// 월 단위 비교·이동용 일련번호
    var index: Int { year * 12 + month - 1 }

    func adding(_ value: Int) -> ReservationMonth {
        let next = index + value
        return ReservationMonth(year: next / 12, month: next % 12 + 1)
    }
}

// MARK: - State
struct OnedayReservationState {
    enum Step: Equatable {
        /// CD_MO_1_option1 날짜·시간·인원수 선택
        case option
        /// CD_MO_1_option2 예약 미리보기
        case preview
    }

    /// 1c 인원수 상한 (서버 attendeeCount 최대값)
    static let maxAttendeeLimit = 999
    /// 1a 당월 기준 과거·미래 각각 최대 1년
    static let monthRange = 12

    var isPresented = false
    /// 비로그인 시 로그인 화면
    var showLogin = false
    var step: Step = .option

    var schedules: [ScheduleInfo] = []
    var ticket: TicketInfo?
    var refundPolicies: [RefundInfo] = []
    /// 수련 등록 시 작성한 예약 시 안내사항 (COC_MO_6 2d). 비어 있으면 nil
    var reservationNote: String?

    var displayedMonth: ReservationMonth = .current
    var selectedDate: String?
    var selectedSessionId: String?
    var attendeeCount = 0

    // MARK: 1a 캘린더
    /// 예약 가능한 수련이 하나라도 있는 날짜
    var bookableDates: Set<String> {
        Set(schedules.filter(\.isBookable).compactMap(\.dayString))
    }

    var canMoveToPreviousMonth: Bool {
        displayedMonth.index > ReservationMonth.current.index - Self.monthRange
    }

    var canMoveToNextMonth: Bool {
        displayedMonth.index < ReservationMonth.current.index + Self.monthRange
    }

    // MARK: 1b 수련 유닛
    /// 선택한 날짜의 수련 (시작 시간순)
    var schedulesOfSelectedDate: [ScheduleInfo] {
        guard let selectedDate else { return [] }
        return schedules
            .filter { $0.dayString == selectedDate }
            .sorted { ($0.startTime ?? "") < ($1.startTime ?? "") }
    }

    var selectedSchedule: ScheduleInfo? {
        guard let selectedSessionId else { return nil }
        return schedules.first { $0.sessionId == selectedSessionId }
    }

    // MARK: 1c 인원수
    /// 남은 자리까지만 선택 가능
    var maxAttendeeCount: Int {
        guard let selectedSchedule else { return 0 }
        return min(selectedSchedule.remainingSeats, Self.maxAttendeeLimit)
    }

    var canIncrease: Bool { attendeeCount < maxAttendeeCount }
    var canDecrease: Bool { attendeeCount > 0 }

    // MARK: 2b 계속
    var selection: OnedayReservationSelection? {
        guard let ticket, let selectedSessionId, attendeeCount > 0 else { return nil }
        return OnedayReservationSelection(
            ticketId: ticket.ticketId,
            sessionId: selectedSessionId,
            attendeeCount: attendeeCount
        )
    }

    // MARK: option2 1b 금액 (서버 결제 금액 = 할인 적용 1인 가격 × 인원)
    var finalPrice: Int { (ticket?.price ?? 0) * attendeeCount }
    var originalPrice: Int { max(ticket?.originalPrice ?? 0, ticket?.price ?? 0) * attendeeCount }
    var discountAmount: Int { originalPrice - finalPrice }
}

// MARK: - Container
@MainActor
final class OnedayReservationContainer: ObservableObject {
    @Published private(set) var state = OnedayReservationState()

    func handleIntent(_ intent: OnedayReservationIntent) {
        switch intent {
        case .start(let detail):
            start(detail: detail)
        case .moveMonth(let value):
            if value < 0, !state.canMoveToPreviousMonth { return }
            if value > 0, !state.canMoveToNextMonth { return }
            state.displayedMonth = state.displayedMonth.adding(value)
        case .selectDate(let date):
            guard state.selectedDate != date else { return }
            state.selectedDate = date
            state.selectedSessionId = nil
            state.attendeeCount = 0
        case .selectSession(let sessionId):
            guard state.schedules.contains(where: { $0.sessionId == sessionId && $0.isBookable }) else { return }
            state.selectedSessionId = sessionId
            // 자리가 더 적은 시간으로 바꾸면 남은 자리에 맞춤
            state.attendeeCount = min(state.attendeeCount, state.maxAttendeeCount)
        case .increaseAttendee:
            if state.canIncrease { state.attendeeCount += 1 }
        case .decreaseAttendee:
            if state.canDecrease { state.attendeeCount -= 1 }
        case .showPreview:
            if state.selection != nil { state.step = .preview }
        case .backToOption:
            state.step = .option
        case .dismiss:
            state.isPresented = false
        }
    }

    func setShowLogin(_ value: Bool) {
        state.showLogin = value
    }

    /// 닫으면 저장하지 않으므로 열 때마다 처음 상태에서 시작
    private func start(detail: YogaClassDetailDTO) {
        guard AuthManager.shared.isAuthenticated else {
            state.showLogin = true
            return
        }
        var next = OnedayReservationState()
        next.schedules = detail.schedules
        next.ticket = detail.tickets.first { $0.ticketType == "ONE_DAY" }
        next.refundPolicies = (detail.policy?.refundPolicies ?? [])
            .sorted { $0.hoursBeforeClass < $1.hoursBeforeClass }
        let note = detail.policy?.reservationNote?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        next.reservationNote = note.isEmpty ? nil : note
        next.isPresented = true
        state = next
    }
}

// MARK: - ScheduleInfo 예약 표시용
extension ScheduleInfo {
    /// 수련 날짜 (yyyy-MM-dd)
    var dayString: String? {
        guard let specificDate, specificDate.count >= 10 else { return nil }
        return String(specificDate.prefix(10))
    }

    var remainingSeats: Int { max(0, remainingCapacity ?? 0) }

    /// 서버가 예약 가능으로 내려준 세션 (마감·이미 예약한 세션은 bookable=false)
    var isBookable: Bool {
        sessionId != nil && bookable == true && remainingSeats > 0
    }
}
