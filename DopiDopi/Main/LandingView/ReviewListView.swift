//
//  ReviewListView.swift
//  YOGHEE
//

import SwiftUI

struct ReviewListView: View {
    let classId: String

    @StateObject private var container: ReviewListContainer
    @ObservedObject private var authManager = AuthManager.shared
    @Environment(\.dismiss) private var dismiss

    /// - initialReviewCount: 첫 응답 전까지 보여줄 총 수련 기록 수 (수업 상세의 reviewCount)
    init(classId: String, initialReviewCount: Int) {
        self.classId = classId
        _container = StateObject(wrappedValue: ReviewListContainer(classId: classId, initialTotalCount: initialReviewCount))
    }

    var body: some View {
        VStack(spacing: 0) {
            navigationBar
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    countHeader
                    dividerLine
                    visibilityChips
                    reviewList
                }
            }
            .pullToRefresh(isRefreshing: container.state.isRefreshing) {
                container.handleIntent(.refresh)
            }
        }
        .background(Color.SandBeige.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task {
            container.handleIntent(.load)
        }
        // 비로그인 상태에서 나만 보기·지도자만 보기를 누르면 로그인 화면 노출
        .sheet(isPresented: Binding(
            get: { container.state.showLoginSheet },
            set: { isPresented in
                if !isPresented && container.state.showLoginSheet {
                    container.handleIntent(authManager.isAuthenticated ? .loginSucceeded : .loginDismissed)
                }
            }
        )) {
            LoginView()
        }
        .onChange(of: authManager.isAuthenticated) { isAuthenticated in
            if isAuthenticated && container.state.showLoginSheet {
                container.handleIntent(.loginSucceeded)
            }
        }
    }

    // MARK: - 1a·1b Navigation Bar

    private var navigationBar: some View {
        ZStack {
            Color.SandBeige
            HStack {
                Button { dismiss() } label: {
                    Image("BackArrow")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 23.ratio(), height: 20.ratio())
                }
                Spacer()
            }
            .padding(.horizontal, 24)

            Text("수련 기록")
                .pretendardFont(.bold, size: 20)
                .foregroundColor(.DarkBlack)
        }
        .frame(height: 60)
    }

    // MARK: - 2a~2c 총 수련 기록 수 + 일러스트

    private var countHeader: some View {
        ZStack(alignment: .top) {
            HStack(alignment: .top, spacing: 0) {
                Image("StarDrawingIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 106.ratio(), height: 98.ratio())
                    .padding(.leading, 28.ratio())
                    .padding(.top, 14)
                Spacer()
                Image("SunFaceIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 124.ratio(), height: 145.ratio())
                    .padding(.trailing, 12.ratio())
            }

            VStack(spacing: 8) {
                Text("총 수련 기록 수")
                    .pretendardFont(.medium, size: 12)
                    .foregroundColor(.Info)
                    .tracking(-0.408)

                Text("\(totalCountFormatted)건")
                    .pretendardFont(.bold, size: 20)
                    .foregroundColor(.DarkBlack)
            }
            .padding(.top, 47)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 145.ratio(), alignment: .top)
    }

    /// 최대 99,999까지 노출, 초과 시 99,999+
    private var totalCountFormatted: String {
        let count = container.state.totalCount
        if count > 99_999 { return "99,999+" }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: count)) ?? "\(count)"
    }

    // MARK: - Divider

    private var dividerLine: some View {
        Rectangle()
            .fill(Color.Info)
            .frame(height: 0.5)
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
    }

    // MARK: - 공개 범위 칩 (전체 / 나만 보기 / 지도자만 보기)

    private var visibilityChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ReviewVisibilityTab.allCases, id: \.self) { tab in
                    visibilityChip(tab)
                }
            }
            .padding(.horizontal, 20)
        }
        .padding(.bottom, 20)
    }

    private func visibilityChip(_ tab: ReviewVisibilityTab) -> some View {
        let isSelected = container.state.selectedTab == tab
        return Button {
            container.handleIntent(.selectTab(tab))
        } label: {
            Text(tab.title)
                .pretendardFont(.medium, size: 12)
                .foregroundColor(.DarkBlack)
                .tracking(-0.408)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background {
                    if isSelected {
                        EllipticalGradient(
                            stops: [
                                .init(color: .NatureGreen, location: 0.40),
                                .init(color: .NatureGreenLight, location: 1.00)
                            ],
                            center: .center
                        )
                    } else {
                        Color.Background
                    }
                }
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Review List

    private var reviewList: some View {
        Group {
            if container.state.isLoading {
                LoadingView()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 60)
            } else if let errorMessage = container.state.errorMessage, container.state.reviews.isEmpty {
                VStack(spacing: 16) {
                    Text(errorMessage)
                        .pretendardFont(.medium, size: 12)
                        .foregroundColor(.Info)
                        .multilineTextAlignment(.center)
                    Button("다시 시도") {
                        container.handleIntent(.load)
                    }
                    .buttonStyle(.bordered)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 60)
                .padding(.horizontal, 24)
            } else if container.state.reviews.isEmpty {
                Text("첫 수련 기록을 남겨보세요!")
                    .pretendardFont(.medium, size: 12)
                    .foregroundColor(.DarkBlack)
                    .tracking(-0.408)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 172)
            } else {
                LazyVStack(spacing: 16) {
                    ForEach(container.state.reviews, id: \.reviewId) { review in
                        ReviewListItemView(review: review)
                    }

                    if container.state.hasNext {
                        if container.state.isLoadingMore {
                            LoadingIconView()
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 20)
                        } else {
                            Color.clear
                                .frame(height: 1)
                                .onAppear {
                                    container.handleIntent(.loadNextPage)
                                }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
            }
        }
    }
}

// MARK: - Review List Item

private struct ReviewListItemView: View {
    let review: YogaReviewDTO

    @State private var currentPage = 0

    /// 사진 목록 (images 우선, 없으면 thumbnail 한 장)
    private var imageUrls: [String] {
        let images = (review.images ?? []).filter { !$0.isEmpty }
        if !images.isEmpty { return images }
        if let thumbnail = review.thumbnail, !thumbnail.isEmpty { return [thumbnail] }
        return []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 사진이 있을 경우 상단에 표시 (여러 장이면 좌우로 넘김)
            if !imageUrls.isEmpty {
                reviewImages
            }

            // 프로필 → 공개 범위 → 기록 내용 → 날짜
            VStack(alignment: .leading, spacing: 12) {
                profileRow
                visibilityTag
                if let content = review.content, !content.isEmpty {
                    Text(content)
                        .pretendardFont(.medium, size: 12)
                        .foregroundColor(.DarkBlack)
                        .tracking(-0.408)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Text(formattedDate)
                    .pretendardFont(.medium, size: 10)
                    .foregroundColor(.Info)
                    .tracking(-0.408)
            }
        }
        .padding(.top, 12)
        .padding(.bottom, 16)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.Background, lineWidth: 1)
        )
    }

    // MARK: - Review Images

    private var reviewImages: some View {
        TabView(selection: $currentPage) {
            ForEach(Array(imageUrls.enumerated()), id: \.offset) { index, urlStr in
                reviewImage(urlStr)
                    .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .frame(maxWidth: .infinity)
        .frame(height: 233)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(alignment: .bottom) {
            if imageUrls.count > 1 {
                pageIndicator
                    .padding(.bottom, 8)
            }
        }
    }

    private func reviewImage(_ urlStr: String) -> some View {
        Group {
            if let url = URL(string: urlStr) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().aspectRatio(contentMode: .fill)
                    default:
                        Rectangle().fill(Color.Background)
                    }
                }
            } else {
                Rectangle().fill(Color.Background)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 233)
        .clipped()
    }

    /// 사진 페이지 표시 (현재 장: MindOrange, 나머지: #D9D9D9)
    private var pageIndicator: some View {
        HStack(spacing: 4) {
            ForEach(imageUrls.indices, id: \.self) { index in
                Circle()
                    .fill(currentPage == index ? Color.MindOrange : Color(hex: "D9D9D9"))
                    .frame(width: 4, height: 4)
            }
        }
    }

    // MARK: - Profile Row

    private var profileRow: some View {
        HStack(alignment: .center, spacing: 8) {
            profileImage
            VStack(alignment: .leading, spacing: 4) {
                Text(review.nickname ?? "")
                    .pretendardFont(.medium, size: 12)
                    .foregroundColor(.DarkBlack)
                    .lineLimit(1)
                Text("Lv.\(review.userLevel ?? 0)")
                    .pretendardFont(.regular, size: 10)
                    .foregroundColor(.DarkBlack)
            }
        }
    }

    private var profileImage: some View {
        Group {
            if let urlStr = review.profileUrl, let url = URL(string: urlStr) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().aspectRatio(contentMode: .fill)
                    default:
                        Circle().fill(Color.Background)
                    }
                }
            } else {
                Circle().fill(Color.Background)
            }
        }
        .frame(width: 33, height: 33)
        .clipShape(Circle())
        .shadow(color: .black.opacity(0.07), radius: 5)
    }

    // MARK: - 공개 범위 태그 (전체 공개 / 나만 보기 / 지도자만 보기)

    @ViewBuilder
    private var visibilityTag: some View {
        if let label = review.visibilityLabel, !label.isEmpty {
            Text(label)
                .pretendardFont(.medium, size: 10)
                .foregroundColor(.DarkBlack)
                .tracking(-0.408)
                .padding(.horizontal, 8)
                .frame(height: 28)
                .background(Color.CleanWhite)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(Color.Background, lineWidth: 1)
                )
        }
    }

    // MARK: - Date Format

    private var formattedDate: String {
        guard let raw = review.createdAt else { return "" }
        let input = DateFormatter()
        input.locale = Locale(identifier: "en_US_POSIX")
        for fmt in ["yyyy-MM-dd'T'HH:mm:ss.SSSZ", "yyyy-MM-dd'T'HH:mm:ssZ", "yyyy-MM-dd"] {
            input.dateFormat = fmt
            if let date = input.date(from: raw) {
                let output = DateFormatter()
                output.locale = Locale(identifier: "ko_KR")
                output.dateFormat = "yyyy년 M월 d일"
                return output.string(from: date)
            }
        }
        return raw
    }
}
