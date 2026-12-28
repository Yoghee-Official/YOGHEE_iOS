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

    /// 시작 시간 기준 오전/오후 그룹 (TMP_MO_1 3b). 수업이 없는 그룹은 제외하고, 시작 시간을 알 수 없는 수업은 라벨 없이 마지막에 노출
    private var groupedClasses: [(label: String, classes: [YogaClassScheduleDTO])] {
        let sorted = classes.sorted { ($0.startTime ?? "") < ($1.startTime ?? "") }
        let grouped = Dictionary(grouping: sorted) { periodLabel(from: $0.startTime) }
        return ["오전", "오후", ""].compactMap { label in
            grouped[label].map { (label: label, classes: $0) }
        }
    }
    
    var body: some View {
        Group {
            if classes.isEmpty {
                MyPageEmptyView(message: "오늘 수업이 없습니다.")
            } else {
                VStack(spacing: 16.ratio()) {
                    ForEach(groupedClasses, id: \.label) { group in
                        VStack(alignment: .leading, spacing: 12.ratio()) {
                            // 오전/오후 레이블
                            if !group.label.isEmpty {
                                Text(group.label)
                                    .pretendardFont(.bold, size: 14)
                                    .foregroundColor(.Info)
                                    .padding(.horizontal, 16.ratio())
                            }
                        
                            // 해당 시간대의 수업 목록
                            VStack(spacing: 12.ratio()) {
                                ForEach(group.classes) { item in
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
    
    /// "10:00" → "오전", "14:00" → "오후"
    private func periodLabel(from startTime: String?) -> String {
        guard let hour = startTime?.split(separator: ":").first.flatMap({ Int($0) }) else { return "" }
        return hour < 12 ? "오전" : "오후"
    }
}

#Preview {
    TodayClassesModuleView(
        classes: [
            YogaClassScheduleDTO(
                classId: "1",
                className: "자연에서 즐기는 야외 요가",
                day: "2025-12-21",
                dayOfWeek: 7,
                thumbnailUrl: "https://via.placeholder.com/160",
                address: "서울 관악구",
                attendance: 23,
                isPast: false,
                startTime: "10:00"
            ),
            YogaClassScheduleDTO(
                classId: "2",
                className: "하타",
                day: "2025-12-21",
                dayOfWeek: 7,
                thumbnailUrl: "https://via.placeholder.com/160",
                address: "정규수련 | 나머지 지도자",
                attendance: 23,
                isPast: false,
                startTime: "11:30"
            ),
            YogaClassScheduleDTO(
                classId: "3",
                className: "자연에서 즐기는 야외 요가",
                day: "2025-12-21",
                dayOfWeek: 7,
                thumbnailUrl: "https://via.placeholder.com/160",
                address: "서울 관악구",
                attendance: 23,
                isPast: false,
                startTime: "14:00"
            ),
            YogaClassScheduleDTO(
                classId: "4",
                className: "저녁 릴랙스 요가",
                day: "2025-12-21",
                dayOfWeek: 7,
                thumbnailUrl: "https://via.placeholder.com/160",
                address: "서울시 강남구",
                attendance: 15,
                isPast: false,
                startTime: "19:00"
            )
        ],
        onItemTap: { classId in
            print("클래스 선택: \(classId)")
        }
    )
}
