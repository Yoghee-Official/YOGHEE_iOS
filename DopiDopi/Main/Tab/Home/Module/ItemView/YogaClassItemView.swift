//
//  YogaClassItemView.swift
//  YOGHEE
//
//  Created by 0ofKim on 10/19/25.
//

import SwiftUI

// MARK: - YogaClass Item View
struct YogaClassItemView: View {
    let yogaClass: ClassDTO
    let ranking: Int?
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 8) {
                // 썸네일 이미지
                ZStack(alignment: .topLeading) {
                    AsyncImage(url: URL(string: yogaClass.thumbnail ?? "")) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Rectangle()
                            .fill(Color.gray.opacity(0.3))
                    }
                    .frame(width: 145.ratio(), height: 145.ratio())
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    
                    // 랭킹이 있는 경우 랭킹 배지 표시
                    if let rank = ranking {
                        RankingBadgeView(rank: rank)
                            .offset(x: 7, y: 7)
                    }
                }
                
                // 텍스트 정보 영역
                VStack(alignment: .leading, spacing: 0) {
                    // 강사명 (10px, Regular)
                    Text("T. \(yogaClass.masterName)")
                        .pretendardFont(.regular, size: 10)
                        .foregroundColor(.black)
                        .lineLimit(1)
                        .frame(height: 24)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    
                    // 클래스 제목 (12px, Bold)
                    Text(yogaClass.className)
                        .pretendardFont(.bold, size: 12)
                        .foregroundColor(.black)
                        .lineLimit(1)
                        .frame(height: 16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    
                    // 평점 (10px, Regular). v0.10.0부터 서버가 별점을 내려주지 않으면 빈 줄로 높이만 유지
                    Text(yogaClass.rating.map { "★ \(String(format: "%.1f", $0)) (\((yogaClass.review ?? 0).formatted()))" } ?? "")
                        .pretendardFont(.regular, size: 10)
                        .foregroundColor(.black)
                        .frame(height: 24)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(width: 145.ratio(), alignment: .leading)
                
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
        .debugViewName(kind: .item)
    }
}

// MARK: - Ranking Badge View
struct RankingBadgeView: View {
    let rank: Int
    
    var body: some View {
        ZStack {
            Image("RankingIcon")
                .resizable()
                .frame(width: 20.ratio(), height: 20.ratio())
            
            Text("\(rank)")
                .pretendardFont(size: 12)
                .foregroundColor(Color.DarkBlack)
        }
        .shadow(color: .black.opacity(0.2), radius: 2, x: 0, y: 1)
    }
}
