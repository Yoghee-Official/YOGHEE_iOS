//
//  OnedayReservationPreviewView.swift
//  YOGHEE
//
//  CD_MO_1_option2 예약 미리보기 (피그마 3:16694)
//  1a 날짜·시간·인원수 / 1b 금액 / 1c 환불정책
//

import SwiftUI

struct OnedayReservationPreviewView: View {
    let state: OnedayReservationState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("예약 미리보기")
                .pretendardFont(.bold, size: 16)
                .foregroundColor(.DarkBlack)
                .padding(.leading, 16)

            VStack(alignment: .leading, spacing: 16) {
                reservationInfo
                dottedDivider
                priceInfo
                if !state.refundPolicies.isEmpty || state.reservationNote != nil {
                    dottedDivider
                    refundInfo
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.CleanWhite)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Color.Background, lineWidth: 1)
            )
        }
        .padding(.horizontal, 16)
        .padding(.top, 24)
        .padding(.bottom, 16)
    }

    // MARK: - 1a 날짜 / 시간 / 인원수
    private var reservationInfo: some View {
        HStack(alignment: .top, spacing: 0) {
            infoColumn(title: "날짜", value: dateText)
            Spacer(minLength: 8)
            infoColumn(title: "시간", value: timeText)
            Spacer(minLength: 8)
            infoColumn(title: "인원수", value: "\(state.attendeeCount)명")
        }
        .padding(.trailing, 24)
    }

    private func infoColumn(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .pretendardFont(.medium, size: 12)
                .foregroundColor(.Info)
            Text(value)
                .pretendardFont(.bold, size: 14)
                .foregroundColor(.DarkBlack)
        }
        .lineLimit(1)
    }

    /// "2025-04-23" → "2025년 04월 23일"
    private var dateText: String {
        let parts = (state.selectedDate ?? "").split(separator: "-")
        guard parts.count == 3 else { return "" }
        return "\(parts[0])년 \(parts[1])월 \(parts[2])일"
    }

    /// "09:00" → "오전 9:00"
    private var timeText: String {
        let parts = (state.selectedSchedule?.startTime ?? "").split(separator: ":")
        guard parts.count >= 2, let hour = Int(parts[0]) else { return "" }
        let displayHour = hour % 12 == 0 ? 12 : hour % 12
        return "\(hour < 12 ? "오전" : "오후") \(displayHour):\(parts[1])"
    }

    // MARK: - 1b 금액
    private var priceInfo: some View {
        VStack(alignment: .leading, spacing: 8) {
            priceRow(title: "정상가", value: priceText(state.originalPrice))
            // 할인이 없으면 숨김
            if state.discountAmount > 0 {
                priceRow(title: "할인 금액", value: "-" + priceText(state.discountAmount))
            }

            Rectangle()
                .fill(Color.Background)
                .frame(height: 1)
                .padding(.vertical, 8)

            HStack(spacing: 8) {
                Text("최종금액")
                    .pretendardFont(.medium, size: 12)
                    .foregroundColor(.Info)
                Text(priceText(state.finalPrice))
                    .pretendardFont(.bold, size: 14)
                    .foregroundColor(.MindOrange)
            }
        }
    }

    private func priceRow(title: String, value: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .foregroundColor(.Info)
            Text(value)
                .foregroundColor(.DarkBlack)
        }
        .pretendardFont(.medium, size: 12)
    }

    private func priceText(_ price: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return (formatter.string(from: NSNumber(value: price)) ?? "\(price)") + "원"
    }

    // MARK: - 1c 환불정책 (24·48·72시간 환불률 + 예약 시 안내사항, 없는 항목은 숨김)
    private var refundInfo: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("환불정책")
            if !state.refundPolicies.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(state.refundPolicies, id: \.hoursBeforeClass) { policy in
                        HStack(alignment: .top, spacing: 6) {
                            Text("•")
                            Text(refundText(policy))
                        }
                    }
                }
                .padding(.leading, 6)
            }
            if let note = state.reservationNote {
                Text(note)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 6)
            }
        }
        .pretendardFont(.medium, size: 12)
        .foregroundColor(.Info)
    }

    private func refundText(_ policy: RefundInfo) -> String {
        let result = policy.refundRate > 0 ? "\(policy.refundRate)% 환불" : "환불 불가"
        return "수련 시작 \(policy.hoursBeforeClass)시간 전 : \(result)"
    }

    // MARK: - 점선 구분 (8pt 점, 간격 8pt)
    private var dottedDivider: some View {
        Line()
            .stroke(Color.SandBeige, style: StrokeStyle(lineWidth: 8, lineCap: .round, dash: [0.01, 16]))
            .frame(height: 8)
            .padding(.horizontal, 4)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.minX, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            }
        }
    }
}
