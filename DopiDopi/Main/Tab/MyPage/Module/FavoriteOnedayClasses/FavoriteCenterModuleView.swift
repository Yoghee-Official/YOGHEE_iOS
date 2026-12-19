//
//  FavoriteCenterModuleView.swift
//  YOGHEE
//
//  Created by 0ofKim on 12/21/25.
//

import SwiftUI

struct FavoriteCenterModuleView: View {
    let centers: [CenterDTO]
    let onItemTap: (String) -> Void
    
    var body: some View {
        Group {
            if centers.isEmpty {
                MyPageEmptyView(message: "찜한 요가원이 없습니다.")
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 12.ratio()) {
                        ForEach(centers, id: \.centerId) { item in
                            YogaCenterItemView(yogaCenter: item, onTap: {
                                // 상품 상세(정규수련 상세)로 이동하므로 요가원의 정규 클래스 ID 전달
                                // (정규수련이 없는 요가원은 이동할 상세가 없어 반응 없음)
                                guard let classId = item.classId else { return }
                                onItemTap(classId)
                            })
                        }
                    }
                    .padding(.horizontal, 16.ratio())
                }
                .padding(.vertical, 12.ratio())
            }
        }
        .debugViewName()
    }
}

#Preview {
    FavoriteCenterModuleView(
        centers: [],
        onItemTap: { _ in }
    )
}
