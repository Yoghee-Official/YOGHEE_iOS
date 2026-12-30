//
//  ClassDetailView.swift
//  YOGHEE
//

import SwiftUI

struct ClassDetailView: View {
    let classId: String

    @StateObject private var container = ClassDetailContainer()
    /// 정규수련 상담 예약 (Alert_16 → CD_MO_2_popup → Alert_17)
    @StateObject private var consultation = ConsultationRequestContainer()
    /// 하루수련 예약 (CD_MO_1_option1 → CD_MO_1_option2)
    @StateObject private var reservation = OnedayReservationContainer()
    @ObservedObject private var authManager = AuthManager.shared
    @Environment(\.dismiss) private var dismiss

    @State private var scrollOffsetY: CGFloat = 0
    @State private var showReviewList = false
    /// 9c 문의하기 → CS_MO_1
    @State private var showFaq = false
    /// CD_MO_1_popup 이미지 전체 팝업
    @State private var showImagePopup = false
    /// MP_MO_1 수련 장소 지도
    @State private var showLocationMap = false
    /// 2a/2b 대표 이미지 현재 페이지 · 스와이프 중 이동량
    @State private var imageIndex = 0
    @State private var imageDragOffset: CGFloat = 0

    /// 3b 리뷰수 탭 시 스크롤할 리뷰 모듈 앵커
    private let reviewAnchorID = "classDetailReviewModule"

    var body: some View {
        // ignoresSafeArea 없이 읽어야 geo.safeAreaInsets.top이 실제 값을 반환함
        GeometryReader { geo in
            let safeTop = geo.safeAreaInsets.top
            let screenWidth = geo.size.width
            // 배경 이미지 visual 높이 = screenWidth (safeArea 포함)
            let imageHeight = screenWidth
            // 카드는 이미지 visual 하단을 20pt 덮음 → safeArea 기준 offset
            let cardTopOffset = max(0, imageHeight - safeTop - 20)
            // 카드 상단이 헤더 하단(safeTop + 60)에 도달하는 스크롤 양
            let headerThreshold = max(0, cardTopOffset - 60)
            let showHeader = scrollOffsetY >= headerThreshold

            ZStack(alignment: .top) {
                if let connectionError = container.state.connectionError {
                    // 연결 오류: 이미지·디테일 시트 대신 오류 화면 (뒤로가기 헤더는 아래 3에서 그대로 노출)
                    Color.SandBeige
                        .ignoresSafeArea()
                    ConnectionErrorView(kind: connectionError)
                } else {
                    // 1. 배경 이미지 — safeArea 까지 확장
                    backgroundImageView(width: screenWidth, height: imageHeight)
                        .frame(width: screenWidth, height: imageHeight)
                        .ignoresSafeArea(edges: .top)

                    // 2. 스크롤 컨텐츠 (디테일 시트)
                    ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 0) {
                            // 2a 대표 이미지 영역: 클릭 시 이미지 전체 팝업(CD_MO_1_popup)
                            // 2b 좌우 스와이프로 이미지 이동 (배경 이미지는 스크롤 뒤에 있어 이 영역에서 제스처를 받음)
                            Color.clear
                                .frame(width: screenWidth, height: cardTopOffset)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    if container.state.detail?.images.isEmpty == false {
                                        showImagePopup = true
                                    }
                                }
                                .simultaneousGesture(imageSwipeGesture(width: screenWidth))

                            // 디테일 시트
                            VStack(spacing: 24) {
                                // 개발된 모듈
                                if let detail = container.state.detail {
                                    ClassInfoModuleView(
                                        detail: detail,
                                        onReviewTap: {
                                            withAnimation(.easeInOut(duration: 0.3)) {
                                                proxy.scrollTo(reviewAnchorID, anchor: .top)
                                            }
                                        },
                                        onFeatureTap: { _ in
                                            // 디스크립션상 반응 없음
                                        }
                                    )
                                    .padding(.top, 24)

                                    InstructorClassModuleView(detail: detail)

                                    FacilitiesModuleView(detail: detail)

                                    ScheduleModuleView(
                                        detail: detail,
                                        onScheduleTap: { _ in
                                            // 디스크립션(6b)상 반응 없음
                                        }
                                    )

                                    LocationModuleView(detail: detail) {
                                        showLocationMap = true
                                    }

                                    ReviewModuleView(
                                        detail: detail,
                                        onShowAll: {
                                            showReviewList = true
                                        },
                                        onItemTap: { reviewId in
                                            print("리뷰 아이템 탭 - reviewId: \(reviewId)")
                                        }
                                    )
                                    // 리뷰 앵커: 고정 헤더(60pt)에 가리지 않도록 모듈 상단보다 위에 둠
                                    .background(alignment: .top) {
                                        Color.clear
                                            .frame(height: 1)
                                            .alignmentGuide(.top) { $0[.top] + 76 }
                                            .id(reviewAnchorID)
                                    }
                                    .navigationDestination(isPresented: $showReviewList) {
                                        ReviewListView(
                                            classId: detail.classId,
                                            initialReviewCount: detail.reviewCount
                                        )
                                    }
                                }
                            }
                            .frame(width: screenWidth)
                            .frame(minHeight: geo.size.height)
                            .background(Color.white)
                            .clipShape(UnevenRoundedRectangle(
                                topLeadingRadius: 24,
                                bottomLeadingRadius: 0,
                                bottomTrailingRadius: 0,
                                topTrailingRadius: 24
                            ))
                        }
                        .frame(width: screenWidth)
                    }
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        Color.clear.frame(height: 92-16)
                    }
                    .onScrollGeometryChange(for: CGFloat.self) { geometry in
                        geometry.contentOffset.y
                    } action: { _, newValue in
                        scrollOffsetY = newValue
                    }
                    }
                }

                // 3. 뒤로가기 헤더
                VStack(spacing: 0) {
                    HStack(alignment: .top, spacing: 0) {
                        Button { dismiss() } label: {
                            Image("BackArrow")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 23.ratio(), height: 20.ratio())
                        }
                        .padding(.top, showHeader ? 24 : 27)
                        .padding(.leading, showHeader ? 24 : 32)
                        .padding(.bottom, showHeader ? 16 : 0)

                        Spacer()
                    }
                    .frame(maxWidth: .infinity, minHeight: 60, alignment: .top)
                    .background(
                        (showHeader ? Color.SandBeige : Color.clear)
                            .ignoresSafeArea(edges: .top)
                            .animation(.easeInOut(duration: 0.15), value: showHeader)
                    )

                    Spacer()
                }

            }
            // 4. 가격/예약 고정 하단바 (z축 최상단) — overlay 사용: ZStack 크기 계산에 영향 없음
            .overlay(alignment: .bottom) {
                if let detail = container.state.detail {
                    PriceReservationBarView(
                        detail: detail,
                        onInquiry: {
                            showFaq = true
                        },
                        onReservation: {
                            reservation.handleIntent(.start(detail: detail))
                        },
                        onConsultation: {
                            consultation.handleIntent(.start(classId: detail.classId))
                        }
                    )
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $showFaq) {
            FaqView(role: .yogini)
        }
        .overlay { consultationOverlay }
        .alert(
            consultation.state.errorMessage ?? "",
            isPresented: Binding(
                get: { consultation.state.errorMessage != nil },
                set: { if !$0 { consultation.handleIntent(.dismissError) } }
            )
        ) {
            Button("확인", role: .cancel) {}
        }
        .sheet(isPresented: Binding(
            get: { consultation.state.showLogin },
            set: { consultation.setShowLogin($0) }
        )) {
            LoginView()
        }
        .onChange(of: authManager.isAuthenticated) { _, isAuthenticated in
            guard isAuthenticated else { return }
            consultation.setShowLogin(false)
            reservation.setShowLogin(false)
            // 이미 예약한 세션 등 로그인 사용자 기준 값으로 갱신
            container.handleIntent(.refresh(classId: classId))
        }
        .sheet(isPresented: Binding(
            get: { reservation.state.showLogin },
            set: { reservation.setShowLogin($0) }
        )) {
            LoginView()
        }
        .sheet(isPresented: Binding(
            get: { reservation.state.isPresented },
            set: { if !$0 { reservation.handleIntent(.dismiss) } }
        )) {
            OnedayReservationSheetView(container: reservation) { selection in
                // TODO: 결제(CO_MO_1) 화면으로 이동
                print("예약 계속 탭 - \(selection)")
            }
        }
        .fullScreenCover(isPresented: $showImagePopup) {
            ClassImagePopupView(imageUrls: container.state.detail?.images ?? [], startIndex: imageIndex)
        }
        .fullScreenCover(isPresented: $showLocationMap) {
            if let center = container.state.detail?.center,
               let lat = center.latitude, let lng = center.longitude {
                ClassLocationMapView(latitude: lat, longitude: lng, placeName: center.name)
            }
        }
        .task {
            container.handleIntent(.load(classId: classId))
        }
    }

    // MARK: - 상담 예약 팝업
    @ViewBuilder
    private var consultationOverlay: some View {
        switch consultation.state.step {
        case .idle:
            EmptyView()
        case .confirm:
            // Alert_16: 닫기 → 직전 화면 유지 / 확인 → 상담 예약 요청
            MessageBoxAlertView(
                message: "상담 예약 하시겠습니까?",
                cancelTitle: "닫기",
                confirmColor: .MindOrange,
                onConfirm: { consultation.handleIntent(.confirmRequest) },
                onDismiss: { consultation.handleIntent(.dismiss) }
            )
        case .phoneForm:
            ConsultationRequestView(
                center: container.state.detail?.center,
                container: consultation
            )
        case .completed:
            // Alert_17: 확인 → 닫힘 (예약·전화번호 저장은 서버에서 이미 완료)
            MessageBoxAlertView(
                message: "상담 예약이 완료되었습니다.",
                confirmColor: .MindOrange,
                onConfirm: { consultation.handleIntent(.dismiss) },
                onDismiss: { consultation.handleIntent(.dismiss) }
            )
        }
    }

    // MARK: - Background Image (2a 대표 이미지 / 2b 인디케이터)
    private var detailImages: [String] {
        container.state.detail?.images ?? []
    }

    private func backgroundImageView(width: CGFloat, height: CGFloat) -> some View {
        let images = detailImages
        return ZStack(alignment: .topLeading) {
            if images.isEmpty {
                Color.gray.opacity(0.2)
            } else {
                HStack(spacing: 0) {
                    ForEach(Array(images.enumerated()), id: \.offset) { _, urlString in
                        AsyncImage(url: URL(string: urlString)) { image in
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } placeholder: {
                            Color.gray.opacity(0.2)
                        }
                        .frame(width: width, height: height)
                        .clipped()
                    }
                }
                .offset(x: -CGFloat(min(imageIndex, images.count - 1)) * width + imageDragOffset)

                if images.count > 1 {
                    ClassDetailImageIndicator(count: images.count, currentIndex: imageIndex)
                        .frame(width: width)
                        // Figma: 360pt 이미지 기준 y 307
                        .offset(y: height * 307 / 360)
                }
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .clipped()
    }

    /// 2b 끝이 있는 스와이프: 첫 페이지에서 좌 / 마지막 페이지에서 우로 넘기면 이동 없음
    private func imageSwipeGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                let dx = value.translation.width
                // 세로 스크롤이 주 방향이면 무시
                guard abs(dx) > abs(value.translation.height) else { return }
                let isEdge = (imageIndex == 0 && dx > 0) || (imageIndex >= detailImages.count - 1 && dx < 0)
                imageDragOffset = isEdge ? dx * 0.25 : dx
            }
            .onEnded { value in
                let dx = value.translation.width
                let predicted = value.predictedEndTranslation.width
                var next = imageIndex
                if abs(dx) > abs(value.translation.height) {
                    if dx < -width * 0.2 || predicted < -width * 0.5 { next += 1 }
                    if dx > width * 0.2 || predicted > width * 0.5 { next -= 1 }
                }
                withAnimation(.easeOut(duration: 0.25)) {
                    imageIndex = min(max(next, 0), max(detailImages.count - 1, 0))
                    imageDragOffset = 0
                }
            }
    }
}

// MARK: - 2b 인디케이터
/// - 이미지 수만큼 점 노출 (최대 5개)
/// - 5장 초과 시 4번째 점을 유지하다가 마지막 페이지에서 5번째 점 활성화
/// - 활성 #FF5520, 비활성 #D9D9D9, 8pt / 간격 4pt
private struct ClassDetailImageIndicator: View {
    let count: Int
    let currentIndex: Int

    private var dotCount: Int { min(count, 5) }

    private var activeDot: Int {
        guard count > 5 else { return currentIndex }
        if currentIndex >= count - 1 { return 4 }
        return min(currentIndex, 3)
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<dotCount, id: \.self) { index in
                Circle()
                    .fill(index == activeDot ? Color.MindOrange : Color(hex: "D9D9D9"))
                    .frame(width: 8, height: 8)
            }
        }
    }
}
