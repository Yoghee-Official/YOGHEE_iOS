//
//  ReviewWriteView.swift
//  YOGHEE
//
//  RC_MO_1_popup 수련 기록 작성 (피그마 SB_MVP 2378:22393 / 방어 2378:22551)
//  1a 수련 정보 / 1b 기록 안내·현황 배지 / 1c 공개 범위 / 1d 내용(필수, 1000자) / 1e 사진(최대 5장) / 2a 닫기 / 2b 등록
//  저장: POST /api/review {classId, userTicketId, content, visibility, imageUrls}
//

import SwiftUI
import PhotosUI

// MARK: - 공개 범위 (1c)
enum ReviewVisibility: String, CaseIterable {
    case publicAll = "PUBLIC"
    case privateOnly = "PRIVATE"
    /// 나만 보기 + "지도자에게만 조용히 공유"
    case leaderOnly = "LEADER"
}

// MARK: - Container
@MainActor
final class ReviewWriteContainer: ObservableObject {
    struct Photo: Identifiable, Equatable {
        let id = UUID().uuidString
        let image: UIImage
        var imageUrl: String?
        var isUploading = true
    }

    struct State: Equatable {
        var visibility: ReviewVisibility = .publicAll
        var content = ""
        var didEditContent = false
        var photos: [Photo] = []
        /// 1b 배지: 이 수련에 남겨진 수련 기록 수 (GET /api/review/writable recordCount)
        var recordCount: Int = 0
        var isSubmitting = false
        var errorMessage: String?
        var didSubmit = false

        var isUploadingPhoto: Bool { photos.contains { $0.isUploading } }
        var trimmedContent: String { content.trimmingCharacters(in: .whitespacesAndNewlines) }
        /// 2b 등록: 1d 미입력 시 비활성화 (사진 업로드 중에도 대기)
        var canSubmit: Bool { !trimmedContent.isEmpty && !isUploadingPhoto && !isSubmitting }
    }

    static let maxLength = 1000
    static let maxPhotos = 5

    @Published private(set) var state = State()
    let reservation: ReservationDTO

    init(reservation: ReservationDTO) {
        self.reservation = reservation
    }

    func loadRecordCount() {
        Task { @MainActor in
            guard let list = try? await APIService.shared.getWritableReviews() else { return }
            let match = list.first { $0.userTicketId != nil && $0.userTicketId == reservation.userTicketId }
                ?? list.first { $0.classId == reservation.classId }
            state.recordCount = match?.recordCount ?? 0
        }
    }

    /// 전체 공개 / 나만 보기 선택. 이미 나만 보기면 지도자 공유 체크를 유지
    func setPublic(_ isPublic: Bool) {
        if isPublic {
            state.visibility = .publicAll
        } else if state.visibility == .publicAll {
            state.visibility = .privateOnly
        }
    }

    func toggleLeaderShare() {
        state.visibility = state.visibility == .leaderOnly ? .privateOnly : .leaderOnly
    }

    func setContent(_ value: String) {
        state.content = String(value.prefix(Self.maxLength))
        state.didEditContent = true
    }

    func addPhotos(_ images: [UIImage]) {
        let room = Self.maxPhotos - state.photos.count
        for image in images.prefix(max(room, 0)) {
            let photo = Photo(image: image)
            state.photos.append(photo)
            Task { @MainActor in
                do {
                    let url = try await APIService.shared.uploadImage(image, type: "review")
                    updatePhoto(photo.id) { $0.imageUrl = url; $0.isUploading = false }
                } catch {
                    state.photos.removeAll { $0.id == photo.id }
                    state.errorMessage = "사진을 올리지 못했어요. 다시 시도해 주세요."
                }
            }
        }
    }

    func removePhoto(_ id: String) {
        state.photos.removeAll { $0.id == id }
    }

    func submit() {
        guard state.canSubmit else {
            state.didEditContent = true
            return
        }
        guard let classId = reservation.classId, let userTicketId = reservation.userTicketId else {
            state.errorMessage = "수련 정보를 확인할 수 없어요."
            return
        }
        state.isSubmitting = true
        let imageUrls = state.photos.compactMap(\.imageUrl)
        Task { @MainActor in
            do {
                try await APIService.shared.createReview(
                    classId: classId,
                    userTicketId: userTicketId,
                    content: state.trimmedContent,
                    visibility: state.visibility.rawValue,
                    imageUrls: imageUrls
                )
                state.isSubmitting = false
                state.didSubmit = true
            } catch {
                state.isSubmitting = false
                if case APIError.serverError(_, _, let message) = error, !message.isEmpty {
                    state.errorMessage = message
                } else {
                    state.errorMessage = "수련 기록을 등록하지 못했어요. 다시 시도해 주세요."
                }
            }
        }
    }

    func dismissError() { state.errorMessage = nil }

    private func updatePhoto(_ id: String, _ change: (inout Photo) -> Void) {
        guard let index = state.photos.firstIndex(where: { $0.id == id }) else { return }
        change(&state.photos[index])
    }
}

// MARK: - View
struct ReviewWriteView: View {
    @StateObject private var container: ReviewWriteContainer
    @State private var pickerItems: [PhotosPickerItem] = []
    @FocusState private var isEditorFocused: Bool

    /// 2a 닫기 (입력 내용 삭제)
    let onClose: () -> Void
    /// 2b 등록 성공
    let onSubmitted: () -> Void

    init(reservation: ReservationDTO, onClose: @escaping () -> Void, onSubmitted: @escaping () -> Void) {
        _container = StateObject(wrappedValue: ReviewWriteContainer(reservation: reservation))
        self.onClose = onClose
        self.onSubmitted = onSubmitted
    }

    private var state: ReviewWriteContainer.State { container.state }

    var body: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture { isEditorFocused = false }

            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 0) {
                        ReservationClassInfo(reservation: container.reservation, showsAttendeeCount: true)
                            .padding(.horizontal, 24)
                            .padding(.top, 24)
                            .padding(.bottom, 24)
                        divider
                        recordGuide
                        divider
                        visibilitySection
                        divider
                        contentSection
                        divider
                        photoSection
                    }
                }
                .scrollDismissesKeyboard(.interactively)

                // 2 영역(닫기/등록)은 스크롤 제외
                buttons
            }
            .background(Color.CleanWhite)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .padding(.horizontal, 16)
            .padding(.vertical, 40)
        }
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            Task {
                var images: [UIImage] = []
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        images.append(image)
                    }
                }
                container.addPhotos(images)
                pickerItems = []
            }
        }
        .onChange(of: state.didSubmit) { _, done in
            if done { onSubmitted() }
        }
        .onAppear { container.loadRecordCount() }
        .alert(
            state.errorMessage ?? "",
            isPresented: Binding(get: { state.errorMessage != nil }, set: { if !$0 { container.dismissError() } })
        ) {
            Button("확인", role: .cancel) {}
        }
        .debugViewName()
    }

    private var divider: some View {
        Rectangle().fill(Color.Background).frame(height: 1).padding(.horizontal, 8)
    }

    // MARK: - 1b 수련 기록 안내 및 현황
    private var recordGuide: some View {
        VStack(spacing: 12) {
            Text("나만의 수련 기록을 남겨볼까요?")
                .pretendardFont(.bold, size: 14)
                .foregroundColor(.DarkBlack)
            Text(state.recordCount == 0
                 ? "첫 수련 기록을 남길 수 있어요!"
                 : "\(recordCountText)명이 자신의 수련 기록을 공유하고 있어요!")
                .pretendardFont(.medium, size: 12)
                .foregroundColor(.DarkBlack)
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(Color.GheeYellow)
                .clipShape(Capsule())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    /// 최대 99,999까지 노출, 초과 시 99,999+
    private var recordCountText: String {
        state.recordCount > 99_999 ? "99,999+" : state.recordCount.formatted()
    }

    // MARK: - 1c 공개 범위 (기본 전체 공개, 나만 보기일 때만 지도자 공유 체크 노출)
    private var visibilitySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("공개 범위")
                .pretendardFont(.regular, size: 12)
                .foregroundColor(.Info)
            HStack(spacing: 8) {
                visibilityChip("전체 공개", isSelected: state.visibility == .publicAll) {
                    container.setPublic(true)
                }
                visibilityChip("나만 보기", isSelected: state.visibility != .publicAll) {
                    container.setPublic(false)
                }
                if state.visibility != .publicAll {
                    leaderShareCheckbox
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 20)
    }

    private func visibilityChip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .pretendardFont(.medium, size: 10)
                .foregroundColor(.DarkBlack)
                .padding(.horizontal, 8)
                .frame(height: 28)
                .background(isSelected ? Color.GheeYellow : Color.CleanWhite)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(isSelected ? Color.clear : Color.Background, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var leaderShareCheckbox: some View {
        Button(action: container.toggleLeaderShare) {
            HStack(spacing: 8) {
                Image(state.visibility == .leaderOnly ? "CheckCircleIconFull" : "CheckCircleIconEmpty")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                Text("지도자에게만 조용히 공유")
                    .pretendardFont(.medium, size: 12)
                    .foregroundColor(.DarkBlack)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(state.visibility == .leaderOnly ? .isSelected : [])
    }

    // MARK: - 1d 내용 (필수, 최대 1000자)
    private var contentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            (Text("오늘도 매트 위에 선 나에게 한마디 해주세요.").foregroundColor(.DarkBlack)
             + Text("*").foregroundColor(.MindOrange))
                .pretendardFont(.medium, size: 12)

            ZStack(alignment: .topLeading) {
                if state.content.isEmpty {
                    Text("ex) 어제보다 조금 더 깊어진 호흡에 만족하는 하루.")
                        .pretendardFont(.regular, size: 12)
                        .foregroundColor(.Info)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
                TextEditor(text: Binding(get: { state.content }, set: { container.setContent($0) }))
                    .pretendardFont(.regular, size: 12)
                    .foregroundColor(.DarkBlack)
                    .scrollContentBackground(.hidden)
                    .focused($isEditorFocused)
                    .frame(minHeight: 80)
            }

            Text("\(state.content.count) / \(ReviewWriteContainer.maxLength)")
                .pretendardFont(.regular, size: 12)
                .foregroundColor(.Info)

            if state.didEditContent && state.trimmedContent.isEmpty {
                Text("* 필수 입력란을 채워주세요.")
                    .pretendardFont(.regular, size: 10)
                    .foregroundColor(.MindOrange)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 20)
    }

    // MARK: - 1e 사진 (최대 5장, 끝이 있는 스와이프, x로 삭제)
    private var photoSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    if state.photos.count < ReviewWriteContainer.maxPhotos {
                        PhotosPicker(
                            selection: $pickerItems,
                            maxSelectionCount: ReviewWriteContainer.maxPhotos - state.photos.count,
                            matching: .images
                        ) {
                            Image(systemName: "plus")
                                .font(.system(size: 28, weight: .light))
                                .foregroundColor(.CleanWhite)
                                .frame(width: 108, height: 72)
                                .background(Color.Background)
                                .cornerRadius(6)
                        }
                    }
                    ForEach(state.photos) { photo in
                        ZStack(alignment: .topTrailing) {
                            Image(uiImage: photo.image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 108, height: 72)
                                .clipped()
                                .cornerRadius(6)
                                .overlay {
                                    if photo.isUploading {
                                        ZStack {
                                            Color.black.opacity(0.3).cornerRadius(6)
                                            ProgressView().tint(.CleanWhite)
                                        }
                                    }
                                }
                            Button {
                                container.removePhoto(photo.id)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(.DarkBlack)
                                    .frame(width: 18, height: 18)
                                    .background(Color.CleanWhite.opacity(0.9))
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .padding(4)
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
            Text("최대 5장까지 등록 가능")
                .pretendardFont(.regular, size: 10)
                .foregroundColor(.Info)
                .padding(.horizontal, 20)
        }
        .padding(.vertical, 20)
    }

    // MARK: - 2a 닫기 / 2b 등록
    private var buttons: some View {
        HStack {
            Button(action: onClose) {
                Text("닫기")
                    .pretendardFont(.bold, size: 14)
                    .foregroundColor(.DarkBlack)
                    .frame(width: 90, height: 40)
                    .background(Color.Background)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                isEditorFocused = false
                container.submit()
            } label: {
                ZStack {
                    if state.isSubmitting {
                        ProgressView().tint(.CleanWhite)
                    } else {
                        Text("등록")
                            .pretendardFont(.bold, size: 14)
                            .foregroundColor(.CleanWhite)
                    }
                }
                .frame(width: 90, height: 40)
                .background(state.canSubmit ? Color.MindOrange : Color.Info)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!state.canSubmit)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 20)
    }
}
