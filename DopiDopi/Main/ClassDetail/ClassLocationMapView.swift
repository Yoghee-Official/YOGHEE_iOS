//
//  ClassLocationMapView.swift
//  YOGHEE
//

import SwiftUI

/// MP_MO_1 수련 장소 지도
/// - 수련 상세 7a 지도를 누르면 전체 화면으로 노출, 수련장소명 말풍선 마커 + 우상단 닫기
struct ClassLocationMapView: View {
    let latitude: Double
    let longitude: Double
    let placeName: String

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            KakaoMapRepresentable(
                latitude: latitude,
                longitude: longitude,
                placeName: placeName
            )
            .ignoresSafeArea(edges: .bottom)
            .clipShape(UnevenRoundedRectangle(
                topLeadingRadius: 24,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 24
            ))

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.DarkBlack)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .padding(.top, 8)
            .padding(.trailing, 12)
        }
        .padding(.top, 8)
        .background(Color.SandBeige.ignoresSafeArea())
        .debugViewName()
    }
}
