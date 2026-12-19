//
//  ClassImagePopupView.swift
//  YOGHEE
//

import SwiftUI

/// CD_MO_1_popup 수련 상세 이미지 전체 팝업
/// - 2a: 대표 이미지 클릭 시 노출
/// - 2b: 인디케이터, 끝이 있는 스와이프 (첫 페이지 좌 / 마지막 페이지 우 스와이프 시 이동 없음)
struct ClassImagePopupView: View {
    let imageUrls: [String]
    @State private var currentIndex: Int
    @Environment(\.dismiss) private var dismiss

    init(imageUrls: [String], startIndex: Int = 0) {
        self.imageUrls = imageUrls
        _currentIndex = State(initialValue: min(max(startIndex, 0), max(imageUrls.count - 1, 0)))
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            VStack(spacing: 16) {
                Spacer(minLength: 0)

                TabView(selection: $currentIndex) {
                    ForEach(Array(imageUrls.enumerated()), id: \.offset) { index, urlString in
                        AsyncImage(url: URL(string: urlString)) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                            case .failure:
                                Color.gray.opacity(0.2)
                            default:
                                ProgressView().tint(.white)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(maxWidth: .infinity)
                .aspectRatio(375.0 / 375.0, contentMode: .fit)

                if imageUrls.count > 1 {
                    indicator
                }

                Spacer(minLength: 0)
            }

            closeButton
        }
        .debugViewName()
    }

    /// 2b 인디케이터: 현재 페이지 MindOrange(#FF5520), 나머지 흰색
    private var indicator: some View {
        HStack(spacing: 4) {
            ForEach(imageUrls.indices, id: \.self) { index in
                Circle()
                    .fill(index == currentIndex ? Color.MindOrange : Color.white)
                    .frame(width: 4, height: 4)
            }
        }
    }

    private var closeButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.DarkBlack)
                .frame(width: 20, height: 20)
                .background(Circle().fill(Color.white))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .padding(.top, 12)
        .padding(.trailing, 16)
    }
}
