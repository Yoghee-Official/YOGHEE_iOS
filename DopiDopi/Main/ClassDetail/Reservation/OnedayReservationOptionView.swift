//
//  OnedayReservationOptionView.swift
//  YOGHEE
//
//  CD_MO_1_option1 하루수련 예약 옵션 (피그마 3:16438)
//  1a 캘린더 / 1b 수련 유닛 / 1c 인원수
//

import SwiftUI

struct OnedayReservationOptionView: View {
    @ObservedObject var container: OnedayReservationContainer

    private var state: OnedayReservationState { container.state }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ReservationCalendarView(
                month: state.displayedMonth,
                bookableDates: state.bookableDates,
                selectedDate: state.selectedDate,
                canMoveToPrevious: state.canMoveToPreviousMonth,
                canMoveToNext: state.canMoveToNextMonth,
                onMoveMonth: { container.handleIntent(.moveMonth($0)) },
                onSelectDate: { container.handleIntent(.selectDate($0)) }
            )
            .padding(.horizontal, 28)

            sessionUnits
                .padding(.top, 12)

            attendeeSection
                .padding(.horizontal, 28)
                .padding(.top, 24)
                .padding(.bottom, 16)
        }
        .padding(.top, 20)
    }

    // MARK: - 1b 수련 유닛
    private var sessionUnits: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(state.schedulesOfSelectedDate, id: \.reservationUnitId) { schedule in
                    ReservationSessionUnitView(
                        schedule: schedule,
                        isSelected: schedule.sessionId != nil && schedule.sessionId == state.selectedSessionId,
                        onTap: {
                            if let sessionId = schedule.sessionId {
                                container.handleIntent(.selectSession(sessionId))
                            }
                        }
                    )
                }
            }
            .padding(.horizontal, 28)
        }
        // 날짜 선택 전에도 자리를 유지해 아래 영역이 밀리지 않게 함
        .frame(height: 44)
    }

    // MARK: - 1c 인원수
    private var attendeeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("인원수")
                .pretendardFont(.bold, size: 16)
                .foregroundColor(.DarkBlack)
                .padding(.horizontal, 4)

            Rectangle()
                .fill(Color.Background)
                .frame(height: 1)

            HStack {
                Text("일반")
                    .pretendardFont(.regular, size: 14)
                    .foregroundColor(.DarkBlack)
                Spacer()
                HStack(spacing: 0) {
                    stepperButton("minus", label: "인원 줄이기", isEnabled: state.canDecrease) {
                        container.handleIntent(.decreaseAttendee)
                    }
                    Text("\(state.attendeeCount)")
                        .pretendardFont(.medium, size: 12)
                        .foregroundColor(.DarkBlack)
                        .monospacedDigit()
                        .frame(maxWidth: .infinity)
                    stepperButton("plus", label: "인원 늘리기", isEnabled: state.canIncrease) {
                        container.handleIntent(.increaseAttendee)
                    }
                }
                .frame(width: 111)
            }
            .padding(.horizontal, 4)
        }
    }

    private func stepperButton(
        _ symbol: String,
        label: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .regular))
                .foregroundColor(isEnabled ? .DarkBlack : .Info)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.Background))
                .contentShape(Rectangle().inset(by: -8))
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(label)
    }
}

private extension ScheduleInfo {
    /// 같은 일정이 여러 날짜로 펼쳐질 수 있어 세션 ID를 우선 사용
    var reservationUnitId: String { sessionId ?? scheduleId }
}

// MARK: - 1b 수련 시간 + 빈자리
private struct ReservationSessionUnitView: View {
    let schedule: ScheduleInfo
    let isSelected: Bool
    let onTap: () -> Void

    private var isBookable: Bool { schedule.isBookable }

    private var backgroundColor: Color {
        if isSelected { return .MindOrange }
        return isBookable ? .CleanWhite : .Info
    }

    private var contentColor: Color {
        isBookable && !isSelected ? .MindOrange : .CleanWhite
    }

    /// 최대 99개, 초과 시 99+
    private var seatsText: String {
        schedule.remainingSeats > 99 ? "빈자리 99+" : "빈자리 \(schedule.remainingSeats)"
    }

    private var timeText: String {
        "\(Self.shortTime(schedule.startTime))-\(Self.shortTime(schedule.endTime))"
    }

    /// "09:30:00" → "9:30"
    private static func shortTime(_ time: String?) -> String {
        guard let parts = time?.split(separator: ":"), parts.count >= 2, let hour = Int(parts[0]) else { return time ?? "" }
        return "\(hour):\(parts[1])"
    }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                Text(timeText)
                    .pretendardFont(.medium, size: 12)
                Rectangle()
                    .frame(width: 64, height: 0.5)
                Text(seatsText)
                    .pretendardFont(.medium, size: 12)
            }
            .lineLimit(1)
            .foregroundColor(contentColor)
            .padding(.horizontal, 4)
            .frame(minWidth: 72)
            .frame(height: 44)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .overlay {
                if isBookable {
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(Color.MindOrange, lineWidth: 1)
                }
            }
        }
        .buttonStyle(ReservationButtonStyle())
        .disabled(!isBookable)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - 1a 캘린더 (월요일 시작)
private struct ReservationCalendarView: View {
    let month: ReservationMonth
    let bookableDates: Set<String>
    let selectedDate: String?
    let canMoveToPrevious: Bool
    let canMoveToNext: Bool
    let onMoveMonth: (Int) -> Void
    let onSelectDate: (String) -> Void

    private let weekDays = ["월", "화", "수", "목", "금", "토", "일"]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    /// 앞쪽 빈 칸은 nil
    private var days: [Int?] {
        let calendar = Calendar(identifier: .gregorian)
        guard let first = calendar.date(from: DateComponents(year: month.year, month: month.month, day: 1)),
              let range = calendar.range(of: .day, in: .month, for: first) else { return [] }
        let leading = (calendar.component(.weekday, from: first) + 5) % 7
        return Array(repeating: nil, count: leading) + range.map { Optional($0) }
    }

    private func dateString(_ day: Int) -> String {
        String(format: "%04d-%02d-%02d", month.year, month.month, day)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.bottom, 24)

            HStack(spacing: 0) {
                ForEach(weekDays, id: \.self) { day in
                    Text(day)
                        .pretendardFont(.medium, size: 12)
                        .foregroundColor(.DarkBlack)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 12)

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day {
                        let date = dateString(day)
                        CalendarDayCell(
                            day: day,
                            dateString: date,
                            isCurrentMonth: true,
                            isReserved: bookableDates.contains(date),
                            isSelected: date == selectedDate,
                            userRole: .yogini,
                            onTap: { onSelectDate(date) }
                        )
                    } else {
                        Color.clear.frame(height: 28)
                    }
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 0) {
            Text(String(month.year))
                .pretendardFont(.bold, size: 16)
                .foregroundColor(.DarkBlack)
                .padding(.leading, 4)
            Spacer()
            arrowButton("LeftArrowIcon", label: "이전 달", isEnabled: canMoveToPrevious) { onMoveMonth(-1) }
            Text("\(month.month)월")
                .pretendardFont(.bold, size: 14)
                .foregroundColor(.DarkBlack)
                .frame(width: 54)
            arrowButton("RightArrowIcon", label: "다음 달", isEnabled: canMoveToNext) { onMoveMonth(1) }
        }
        .frame(height: 28)
    }

    private func arrowButton(
        _ image: String,
        label: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(image)
                .frame(width: 32, height: 28)
                .contentShape(Rectangle().inset(by: -6))
                .opacity(isEnabled ? 1 : 0.3)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(label)
    }
}
