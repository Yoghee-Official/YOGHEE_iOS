//
//  TodayClassesModuleView.swift
//  YOGHEE
//
//  Created by 0ofKim on 12/21/25.
//

import SwiftUI

struct TodayClassesModuleView: View {
    let classes: [YogaClassScheduleDTO]
    let onItemTap: (String) -> Void

    @State private var attendanceCheckItem: YogaClassScheduleDTO?

    // 날짜별로 그룹화
    private var groupedClasses: [(date: String, classes: [YogaClassScheduleDTO])] {
        let grouped = Dictionary(grouping: classes) { classItem -> String in
            formatDateLabel(from: classItem.dayString)
        }
        
        // 날짜 순서대로 정렬하고 tuple label 변환
        return grouped.sorted { first, second in
            // 원본 날짜로 정렬 (첫 번째 아이템의 day 사용)
            guard let firstDate = first.value.first?.dayString,
                  let secondDate = second.value.first?.dayString else {
                return false
            }
            return firstDate < secondDate
        }.map { (date: $0.key, classes: $0.value) }
    }
    
    var body: some View {
        Group {
            if classes.isEmpty {
                MyPageEmptyView(message: "오늘 수업이 없습니다.")
            } else {
                VStack(spacing: 16.ratio()) {
                    ForEach(groupedClasses, id: \.date) { group in
                        VStack(alignment: .leading, spacing: 12.ratio()) {
                            // 날짜 레이블
                            Text(group.date)
                                .pretendardFont(.bold, size: 14)
                                .foregroundColor(.Info)
                                .padding(.horizontal, 16.ratio())
                        
                            // 해당 날짜의 수업 목록
                            VStack(spacing: 12.ratio()) {
                                ForEach(group.classes, id: \.classId) { item in
                                    YogaClassScheduleItemView(
                                        item: item,
                                        onTap: { onItemTap(item.classId) },
                                        userRole: .instructor,
                                        showAttendanceButton: true,
                                        onAttendanceCheckTap: {
                                            attendanceCheckItem = item
                                        }
                                    )
                                }
                            }
                            .padding(.horizontal, 16.ratio())
                        }
                    }
                }
                .padding(.vertical, 16)
            }
        }
        .debugViewName()
        .sheet(item: $attendanceCheckItem) { item in
            AttendanceCheckBottomSheetView(classItem: item)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.hidden)
        }
    }
    
    // MARK: - Helper Methods
    
    /// "yyyy-MM-dd"를 "12월 21일" 형태로 포맷
    private func formatDateLabel(from dateString: String) -> String {
        let parts = dateString.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return dateString }
        return "\(parts[1])월 \(parts[2])일"
    }
}

#Preview {
    TodayClassesModuleView(
        classes: [
            YogaClassScheduleDTO(
                classId: "1",
                className: "자연에서 즐기는 야외 요가",
                day: "2025-12-21",
                dayOfWeek: 6,
                thumbnailUrl: "https://via.placeholder.com/160",
                address: "서울 관악구",
                attendance: 23,
                isPast: false
            ),
            YogaClassScheduleDTO(
                classId: "2",
                className: "하타",
                day: "2025-12-21",
                dayOfWeek: 6,
                thumbnailUrl: "https://via.placeholder.com/160",
                address: "정규수련 | 나머지 지도자",
                attendance: 23,
                isPast: false
            ),
            YogaClassScheduleDTO(
                classId: "3",
                className: "자연에서 즐기는 야외 요가",
                day: "2025-12-22",
                dayOfWeek: 0,
                thumbnailUrl: "https://via.placeholder.com/160",
                address: "서울 관악구",
                attendance: 23,
                isPast: false
            ),
            YogaClassScheduleDTO(
                classId: "4",
                className: "저녁 릴랙스 요가",
                day: "2025-12-23",
                dayOfWeek: 1,
                thumbnailUrl: "https://via.placeholder.com/160",
                address: "서울시 강남구",
                attendance: 15,
                isPast: false
            )
        ],
        onItemTap: { classId in
            print("클래스 선택: \(classId)")
        }
    )
}
