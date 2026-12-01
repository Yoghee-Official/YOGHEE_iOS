//
//  SavedClassListView.swift
//  YOGHEE
//
//  요기니 마이페이지 > 찜한 수련/요가원 "목록 더보기" > 수련 저장 목록 (BM_MO_1, Figma 3-6792)
//  - 필터 적용 상태 3-7084, 필터 팝업 3-6864(OC_MO_1과 같은 카테고리 필터 시트 사용), 방어문구 3-6389
//

import SwiftUI

struct SavedClassListView: View {
    @StateObject private var container: SavedClassListContainer

    /// 3a 수업 유닛 클릭 → 수련 상세
    let onClassTap: (String) -> Void
    /// 저장 목록에서 제거되었을 때 (마이페이지 찜 모듈 새로고침)
    let onFavoritesChanged: (() -> Void)?

    /// initialTab: 찜한 수련 더보기 → 하루수련, 찜한 요가원 더보기 → 정규수련
    init(
        initialTab: OpenedClassTab = .all,
        onClassTap: @escaping (String) -> Void,
        onFavoritesChanged: (() -> Void)? = nil
    ) {
        _container = StateObject(wrappedValue: SavedClassListContainer(initialTab: initialTab))
        self.onClassTap = onClassTap
        self.onFavoritesChanged = onFavoritesChanged
    }

    private let columns = [
        GridItem(.flexible(), spacing: 7.ratio()),
        GridItem(.flexible(), spacing: 7.ratio())
    ]

    var body: some View {
        VStack(spacing: 0) {
            // 2a / 2b: 카테고리 필터 + 전체/하루수련/정규수련
            filterBar
                .padding(.horizontal, 16.ratio())
                .padding(.top, 16.ratio())
                .padding(.bottom, 22.ratio())

            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.SandBeige)
        // 1a: 뒤로가기 + 타이틀
        .customNavigationBar(title: "저장 목록")
        .onAppear {
            container.onFavoritesChanged = onFavoritesChanged
            // 상세에서 돌아올 때 다시 불러오지 않도록 첫 진입에만 로딩
            container.handleIntent(.loadIfNeeded)
        }
        .sheet(isPresented: Binding(
            get: { container.state.showCategoryFilter },
            set: { container.handleIntent(.showCategoryFilter($0)) }
        )) {
            OpenedClassCategoryFilterSheet(
                sections: container.state.categorySections,
                selectedCodes: container.state.selectedCategoryCodes
            ) {
                container.handleIntent(.applyCategoryFilter($0))
            }
        }
        .overlay {
            if container.state.pendingRemove != nil {
                // Alert_3 (확인 버튼만, 바깥 딤 영역 탭 시 닫힘)
                // TODO: 기획 확인 중 - 취소 버튼 추가되면 cancelTitle: "닫기" 적용
                MessageBoxAlertView(
                    message: "저장 목록에서 제거하시겠습니까?",
                    onConfirm: { container.handleIntent(.confirmRemove) },
                    onDismiss: { container.handleIntent(.dismissRemove) }
                )
            } else if let message = container.state.alertMessage {
                MessageBoxAlertView(
                    message: message,
                    onConfirm: { container.handleIntent(.dismissAlert) },
                    onDismiss: { container.handleIntent(.dismissAlert) }
                )
            } else if container.state.isRemoving || container.state.isPreparingFilter {
                LoadingView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black.opacity(0.1))
            }
        }
    }

    // MARK: - 2a / 2b
    private var filterBar: some View {
        HStack(spacing: 0) {
            // 2a: 선택된 필터가 있으면 활성화 (Figma 3-7084)
            let isActive = container.state.isCategoryFilterActive
            Button {
                container.handleIntent(.showCategoryFilter(true))
            } label: {
                HStack(spacing: 4) {
                    Text("카테고리")
                        .pretendardFont(.medium, size: 12)
                        .tracking(-0.408)
                    Image("FilterSettingIcon")
                        .renderingMode(.template)
                        .resizable()
                        .frame(width: 16, height: 16)
                }
                .foregroundColor(isActive ? .MindOrange : .DarkBlack)
                .frame(width: 80, height: 30)
                .background(Color.CleanWhite)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(isActive ? Color.MindOrange : Color.Background, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Spacer(minLength: 8)

            // 2b
            HStack(spacing: 8.ratio()) {
                ForEach(OpenedClassTab.allCases, id: \.self) { tab in
                    Button {
                        container.handleIntent(.selectTab(tab))
                    } label: {
                        Text(tab.title)
                            .pretendardFont(.medium, size: 12)
                            .foregroundColor(.DarkBlack)
                            .tracking(-0.408)
                            .padding(.horizontal, 12.ratio())
                            .padding(.vertical, 8)
                            .background(container.state.selectedTab == tab ? Color.NatureGreen : Color.Background)
                            .clipShape(RoundedRectangle(cornerRadius: 32))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 3a: 수업 유닛 목록
    @ViewBuilder
    private var content: some View {
        if container.state.isLoading {
            Spacer()
            LoadingView()
            Spacer()
        } else if let connectionError = container.state.connectionError {
            ConnectionErrorView(kind: connectionError)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if container.state.visibleClasses.isEmpty {
            // 방어문구 (Figma 3-6389)
            Spacer()
            Text("저장된 수련이 없습니다.")
                .pretendardFont(.medium, size: 12)
                .foregroundColor(.Info)
                .tracking(-0.408)
            Spacer()
        } else {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12.ratio()) {
                    ForEach(container.state.visibleClasses) { item in
                        SavedClassCardView(
                            item: item,
                            onTap: { onClassTap(item.classId) },
                            onBookmarkTap: { container.handleIntent(.requestRemove(item)) }
                        )
                    }
                }
                .padding(.horizontal, 16.ratio())
                .padding(.bottom, 40.ratio())
            }
            .pullToRefresh(isRefreshing: container.state.isRefreshing) {
                container.handleIntent(.refresh)
            }
        }
    }
}

// MARK: - 3a: 수업 유닛
private struct SavedClassCardView: View {
    let item: FavoriteClassDTO
    let onTap: () -> Void
    let onBookmarkTap: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 8) {
                    thumbnail

                    VStack(alignment: .leading, spacing: 0) {
                        // 선생님: 최대 8자, 초과 시 말줄임
                        Text("T. \(Self.truncated(item.masterName ?? "", maxLength: 8))")
                            .pretendardFont(.regular, size: 10)
                            .frame(height: 24)
                        // 수업명: 최대 14자, 초과 시 말줄임
                        Text(Self.truncated(item.className ?? "", maxLength: 14))
                            .pretendardFont(.bold, size: 12)
                            .frame(height: 16)
                        // TODO: 리뷰(평점) 삭제 예정 - 유닛 디자인 가이드 나오면 교체
                        Text("리뷰 삭제 예정")
                            .pretendardFont(.regular, size: 10)
                            .frame(height: 24)
                    }
                    .foregroundColor(.DarkBlack)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // 북마크 버튼 (활성화 상태): 클릭 시 Alert_3
            Button(action: onBookmarkTap) {
                Image("SaveIconSmall")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 16)
                    .padding(8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    /// 상세 페이지 대표 이미지 - 가로 비율 맞춤, 남는 위아래는 가운데 기준으로 잘라냄
    private var thumbnail: some View {
        Color.Background
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let urlString = item.thumbnail, let url = URL(string: urlString) {
                    AsyncImage(url: url) { image in
                        image
                            .resizable()
                            .scaledToFill()
                    } placeholder: {
                        Color.Background
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private static func truncated(_ text: String, maxLength: Int) -> String {
        text.count > maxLength ? String(text.prefix(maxLength)) + "..." : text
    }
}

#Preview {
    NavigationStack {
        SavedClassListView(onClassTap: { _ in })
    }
}
