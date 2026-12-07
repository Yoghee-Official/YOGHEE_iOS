//
//  CategoryItemView.swift
//  YOGHEE
//
//  Created by 0ofKim on 12/8/25.
//

import SwiftUI

enum CategoryItemSize: Equatable {
    case small    // 93x73 (OneDayCategoryModuleView 2x2 그리드)
    case normal   // 109x70 (RegularCategoryModuleView)
    case wide     // 226x70
    case large    // 145x150 (OneDayCategoryModuleView 피처드 카드)

    var width: CGFloat {
        switch self {
        case .small:  return 93
        case .normal: return 109
        case .wide:   return 226
        case .large:  return 145
        }
    }

    var height: CGFloat {
        switch self {
        case .small:         return 73
        case .normal, .wide: return 70
        case .large:         return 150
        }
    }
}

struct CategoryItemView: View {
    let category: CategoryDTO
    let size: CategoryItemSize
    /// 로컬 에셋 배경 (정규수련 위치탐색)
    var backgroundImageName: String? = nil
    /// 서버 이미지 배경 (하루수련 취향탐색, 카테고리 메타 imageUrl). 없거나 실패하면 흰 배경
    var backgroundImageURL: String? = nil
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            ZStack {
                backgroundLayer
                textLayer
            }
            .frame(width: size.width, height: size.height)
        }
        .buttonStyle(.plain)
        .debugViewName(kind: .item)
    }

    @ViewBuilder
    private var backgroundLayer: some View {
        if let imageName = backgroundImageName {
            Image(imageName)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: size.width, height: size.height)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        } else if let urlString = backgroundImageURL, !urlString.isEmpty, let url = URL(string: urlString) {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    plainBackground
                }
            }
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            plainBackground
        }
    }

    private var plainBackground: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color.white)
            .frame(width: size.width, height: size.height)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.Background.opacity(0.8), lineWidth: 1)
            )
    }

    @ViewBuilder
    private var textLayer: some View {
        if size == .large {
            VStack(spacing: 2) {
                Text("언제나 새로운")
                    .pretendardFont(.medium, size: 10)
                    .foregroundColor(.DarkBlack)
                Text(category.name)
                    .pretendardFont(.bold, size: 16)
                    .foregroundColor(.DarkBlack)
            }
        } else {
            Text(category.name)
                .pretendardFont(.bold, size: 12)
                .foregroundColor(.black)
        }
    }
}

#Preview {
    HStack {
        CategoryItemView(
            category: CategoryDTO(categoryId: "unique_yoga", name: "이색 요가"),
            size: .large,
            onTap: {}
        )
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                CategoryItemView(category: CategoryDTO(categoryId: "relax", name: "릴렉스"), size: .small, onTap: {})
                CategoryItemView(category: CategoryDTO(categoryId: "power", name: "파워"), size: .small, onTap: {})
            }
            HStack(spacing: 6) {
                CategoryItemView(category: CategoryDTO(categoryId: "seoul", name: "서울"), size: .small, backgroundImageName: "RegularCategory2", onTap: {})
                CategoryItemView(category: CategoryDTO(categoryId: "traditional_yoga", name: "전통 요가"), size: .small, onTap: {})
            }
        }
    }
    .padding()
    .background(Color.gray.opacity(0.1))
}
