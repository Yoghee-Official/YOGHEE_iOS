//
//  LeaderIntroductionView.swift
//  YOGHEE
//
//  TP_MO_1 지도자 프로필 등록 (프로필 소개) - 피그마 698:17850
//  1a 뒤로가기(저장 안 함) / 1b 타이틀 / 2a 안내 / 2b 요가 경력(0~20, 햅틱) / 2c 소개 내용(최대 260자)
//  3a 상세 프로필 / 3b 자격증 / 3c 이력 / 3e 수련 사진(최대 10장) / 4a 등록
//  (개인 페이지 추가 체크박스와 3d SNS는 MVP 이후)
//  저장: PUT /api/my/leader/introduction {introduction, career, histories, practicePhotos}
//

import SwiftUI
import PhotosUI

struct LeaderIntroductionView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var career: Int
    @State private var introduction: String
    @State private var isSaving = false
    @State private var errorMessage: String?
    @FocusState private var isEditorFocused: Bool
    @State private var certificates: [BulletRow] = []
    @State private var histories: [BulletRow]
    @State private var photos: [PracticePhoto]
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var showCertificateNotice = false

    /// 저장 성공 후 마이페이지 새로고침
    let onSaved: () -> Void

    private let maxLength = 260
    private let maxCareer = 20
    private let maxPhotos = 10

    init(
        introduction: String?,
        career: Int?,
        histories: [String],
        practicePhotos: [String],
        onSaved: @escaping () -> Void
    ) {
        _histories = State(initialValue: histories.map { BulletRow(text: $0) })
        _photos = State(initialValue: practicePhotos.map { PracticePhoto(imageUrl: $0) })
        _introduction = State(initialValue: introduction ?? "")
        _career = State(initialValue: min(max(career ?? 0, 0), 20))
        self.onSaved = onSaved
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // 2a 타이틀
                    Text("선생님에 대한 소개를 작성해주세요.")
                        .pretendardFont(.bold, size: 16)
                        .foregroundColor(.DarkBlack)
                    Text("상세페이지에 노출될 내용을 간략하게 작성해주면 됩니다.")
                        .pretendardFont(.regular, size: 10)
                        .foregroundColor(.Info)
                        .padding(.top, 8)

                    careerCard
                        .padding(.top, 12)

                    introductionCard
                        .padding(.top, 16)

                    detailProfileSection
                        .padding(.top, 24)
                }
                .padding(.horizontal, 16)
                .padding(.top, 24)
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.interactively)

            // 4a 등록
            Button(action: save) {
                ZStack {
                    if isSaving {
                        ProgressView()
                    } else {
                        Text("등록")
                            .pretendardFont(.semiBold, size: 15)
                            .foregroundColor(canSave ? .DarkBlack : .Info)
                    }
                }
                .frame(width: 208.ratio(), height: 48.ratio())
                .background(canSave ? Color.GheeYellow : Color.Background)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!canSave)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(Color.SandBeige)
        .customNavigationBar(title: "프로필 소개")
        .alert(
            errorMessage ?? "",
            isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button("확인", role: .cancel) {}
        }
        // TODO: 서버에 자격증 저장 필드가 생기면 함께 저장하고 이 안내는 제거
        .alert("자격증은 아직 저장되지 않아요", isPresented: $showCertificateNotice) {
            Button("확인", role: .cancel) { dismiss() }
        } message: {
            Text("자격증을 제외한 나머지 내용은 저장했어요.")
        }
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            pickerItems = []
            addPhotos(items)
        }
        .debugViewName()
    }

    /// 사진이 모두 올라간 뒤에 등록 가능
    private var canSave: Bool { !isSaving && !photos.contains { $0.isUploading } }

    // MARK: - 2b 요가 경력
    private var careerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            (Text("총 요가 경력 ").foregroundColor(.DarkBlack)
             + Text("(강사 경력 기준으로 책정해주세요)").foregroundColor(.MindOrange))
                .pretendardFont(.medium, size: 12)

            CareerSlider(value: $career, maxValue: maxCareer)
                .frame(height: 24)

            HStack {
                Spacer()
                Text("\(career)년")
                    .pretendardFont(.medium, size: 12)
                    .foregroundColor(.MindOrange)
                    .contentTransition(.numericText(value: Double(career)))
                    .animation(.easeOut(duration: 0.15), value: career)
            }
        }
        .padding(16)
        .background(Color.CleanWhite)
        .cornerRadius(8)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.Background, lineWidth: 1))
    }

    // MARK: - 2c 소개 내용 (최대 260자)
    private var introductionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("내용")
                .pretendardFont(.medium, size: 12)
                .foregroundColor(.DarkBlack)

            ZStack(alignment: .topLeading) {
                if introduction.isEmpty {
                    Text("소개 작성")
                        .pretendardFont(.regular, size: 12)
                        .foregroundColor(.DarkBlack)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
                TextEditor(text: Binding(
                    get: { introduction },
                    set: { introduction = String($0.prefix(maxLength)) }
                ))
                .pretendardFont(.regular, size: 12)
                .foregroundColor(.DarkBlack)
                .scrollContentBackground(.hidden)
                .focused($isEditorFocused)
                .frame(minHeight: 120)
            }

            Text("\(introduction.count) / \(maxLength)")
                .pretendardFont(.regular, size: 10)
                .foregroundColor(.Info)
        }
        .padding(16)
        .background(Color.CleanWhite)
        .cornerRadius(8)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.Background, lineWidth: 1))
    }

    // MARK: - 3a 상세 프로필
    private var detailProfileSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text("상세 프로필")
                    .pretendardFont(.bold, size: 16)
                    .foregroundColor(.DarkBlack)
                Text("상세 프로필 작성 시, 개인 페이지에 노출됩니다.")
                    .pretendardFont(.bold, size: 10)
                    .foregroundColor(.Info)
            }
            .padding(.leading, 8)
            .padding(.bottom, 16)

            VStack(spacing: 16) {
                BulletInputCard(title: "자격증", rows: $certificates)
                // 서버 제한: 이력 한 줄 최대 500자
                BulletInputCard(title: "이력 (수업, 워크숍 등)", rows: $histories, maxLength: 500)
                practicePhotoCard
            }
        }
    }

    // MARK: - 3e 수련 사진 (최대 10장, x로 삭제)
    private var practicePhotoCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("수련 사진")
                    .foregroundColor(.DarkBlack)
                Spacer()
                if photos.count < maxPhotos {
                    PhotosPicker(
                        selection: $pickerItems,
                        maxSelectionCount: maxPhotos - photos.count,
                        matching: .images
                    ) {
                        Text("+ 추가")
                            .foregroundColor(.DarkBlack)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .pretendardFont(.medium, size: 12)
            .padding(.horizontal, 20)

            if !photos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(photos) { photo in
                            practicePhotoThumbnail(photo)
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
        }
        .padding(.vertical, 20)
        .background(Color.CleanWhite)
        .cornerRadius(8)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.Background, lineWidth: 1))
    }

    private func practicePhotoThumbnail(_ photo: PracticePhoto) -> some View {
        Color.Background
            .frame(width: 108, height: 72)
            .overlay {
                if let image = photo.image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else if let urlString = photo.imageUrl, let url = URL(string: urlString) {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Color.Background
                    }
                }
            }
            .overlay {
                if photo.isUploading {
                    ZStack {
                        Color.black.opacity(0.3)
                        ProgressView().tint(.CleanWhite)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(alignment: .topTrailing) {
                Button {
                    photos.removeAll { $0.id == photo.id }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.DarkBlack)
                        .frame(width: 19, height: 19)
                        .background(Color.Background)
                        .clipShape(Circle())
                        .padding(4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("사진 삭제")
            }
    }

    private func addPhotos(_ items: [PhotosPickerItem]) {
        Task { @MainActor in
            for item in items {
                guard photos.count < maxPhotos else { return }
                guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                    errorMessage = "사진을 불러오지 못했어요. 다시 시도해 주세요."
                    continue
                }
                let photo = PracticePhoto(image: image, isUploading: true)
                photos.append(photo)
                upload(photo, image: image)
            }
        }
    }

    private func upload(_ photo: PracticePhoto, image: UIImage) {
        Task { @MainActor in
            do {
                let url = try await APIService.shared.uploadImage(image, type: "profile")
                guard let index = photos.firstIndex(where: { $0.id == photo.id }) else { return }
                photos[index].imageUrl = url
                photos[index].isUploading = false
            } catch {
                photos.removeAll { $0.id == photo.id }
                errorMessage = "사진을 올리지 못했어요. 다시 시도해 주세요."
            }
        }
    }

    private func save() {
        isEditorFocused = false
        isSaving = true
        Task { @MainActor in
            do {
                try await APIService.shared.updateLeaderIntroduction(
                    introduction: introduction,
                    career: career,
                    histories: histories.savedTexts,
                    practicePhotos: photos.compactMap(\.imageUrl)
                )
                isSaving = false
                onSaved()
                if certificates.savedTexts.isEmpty {
                    dismiss()
                } else {
                    showCertificateNotice = true
                }
            } catch {
                isSaving = false
                errorMessage = "프로필 소개를 저장하지 못했어요. 다시 시도해 주세요."
            }
        }
    }
}

// MARK: - 3e 수련 사진 한 장
private struct PracticePhoto: Identifiable {
    let id = UUID()
    /// 이번에 고른 사진 (서버에 있던 사진은 nil)
    var image: UIImage? = nil
    var imageUrl: String? = nil
    var isUploading = false
}

// MARK: - 3b·3c 글머리 기호 입력 카드
private struct BulletRow: Identifiable, Equatable {
    let id = UUID()
    var text: String
}

private extension Array where Element == BulletRow {
    /// 앞뒤 공백을 지우고 빈 줄을 뺀 저장용 목록
    var savedTexts: [String] {
        map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
}

/// 기본은 제목과 "+ 추가"만 보이고, 누르면 텍스트 필드가 펼쳐짐. 줄바꿈하면 다음 항목이 생김
private struct BulletInputCard: View {
    let title: String
    @Binding var rows: [BulletRow]
    var maxLength: Int? = nil

    @FocusState private var focusedRow: UUID?
    /// 새로 추가돼 화면에 그려지면 포커스를 받을 줄
    @State private var pendingFocus: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title)
                    .foregroundColor(.DarkBlack)
                Spacer()
                if rows.isEmpty {
                    Button(action: { insertRow(at: 0) }) {
                        Text("+ 추가")
                            .foregroundColor(.DarkBlack)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            if !rows.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(rows) { row in
                        HStack(alignment: .top, spacing: 8) {
                            Text("•")
                                .foregroundColor(.DarkBlack)
                            TextField("", text: text(of: row), axis: .vertical)
                                .foregroundColor(.DarkBlack)
                                .focused($focusedRow, equals: row.id)
                                .onSubmit { insertRow(after: row) }
                                .onAppear {
                                    guard pendingFocus == row.id else { return }
                                    DispatchQueue.main.async {
                                        focusedRow = row.id
                                        pendingFocus = nil
                                    }
                                }
                        }
                    }
                }
                .padding(.leading, 8)
            }
        }
        .pretendardFont(.medium, size: 12)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.CleanWhite)
        .cornerRadius(8)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.Background, lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture {
            if let last = rows.last { focusedRow = last.id }
        }
        .onChange(of: focusedRow) { _, focused in
            // 입력을 마치면 빈 줄을 정리 (모두 비면 "+ 추가" 상태로 돌아감)
            guard focused == nil else { return }
            Task { @MainActor in
                // 다음 줄로 포커스가 옮겨가는 중일 수 있어 잠시 뒤 확인
                try? await Task.sleep(nanoseconds: 300_000_000)
                guard focusedRow == nil, pendingFocus == nil else { return }
                rows.removeAll { $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            }
        }
    }

    private func text(of row: BulletRow) -> Binding<String> {
        Binding(
            get: { rows.first { $0.id == row.id }?.text ?? "" },
            set: { newValue in
                guard let index = rows.firstIndex(where: { $0.id == row.id }) else { return }
                let lines = newValue.components(separatedBy: .newlines).map(limited)
                rows[index].text = lines[0]
                guard lines.count > 1 else { return }
                let added = lines.dropFirst().map { BulletRow(text: $0) }
                pendingFocus = added.last?.id
                rows.insert(contentsOf: added, at: index + 1)
            }
        )
    }

    private func limited(_ value: String) -> String {
        guard let maxLength else { return value }
        return String(value.prefix(maxLength))
    }

    /// 리턴 키: 내용이 있으면 다음 항목을 추가, 비어 있으면 입력 종료
    private func insertRow(after row: BulletRow) {
        guard let index = rows.firstIndex(where: { $0.id == row.id }),
              !rows[index].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        insertRow(at: index + 1)
    }

    private func insertRow(at index: Int) {
        let row = BulletRow(text: "")
        pendingFocus = row.id
        rows.insert(row, at: index)
    }
}

// MARK: - 2b 경력 슬라이더 (0~20, 한 칸 이동마다 햅틱)
private struct CareerSlider: View {
    @Binding var value: Int
    let maxValue: Int

    private let haptic = UISelectionFeedbackGenerator()

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let thumb: CGFloat = 20
            let track = width - thumb
            let x = track * CGFloat(value) / CGFloat(maxValue)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.Background)
                    .frame(height: 4)
                    .padding(.horizontal, thumb / 2)
                Capsule()
                    .fill(Color.MindOrange)
                    .frame(width: x, height: 4)
                    .padding(.leading, thumb / 2)
                Image(systemName: "staroflife.fill")
                    .font(.system(size: thumb))
                    .foregroundColor(.MindOrange)
                    .frame(width: thumb, height: thumb)
                    .offset(x: x)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let ratio = min(max((drag.location.x - thumb / 2) / track, 0), 1)
                        let newValue = Int((ratio * CGFloat(maxValue)).rounded())
                        if newValue != value {
                            value = newValue
                            haptic.selectionChanged()
                        }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel("총 요가 경력")
            .accessibilityValue("\(value)년")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: value = min(value + 1, maxValue)
                case .decrement: value = max(value - 1, 0)
                @unknown default: break
                }
            }
        }
    }
}
