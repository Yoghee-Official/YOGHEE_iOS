//
//  OnedayClassImageRegisterView.swift
//  YOGHEE
//
//  클래스 생성_이미지 등록 화면 (피그마 2987-15478)
//

import SwiftUI
import AVFoundation
import Photos

struct OnedayClassImageRegisterView: View {
    /// 1c 문의하기: A18 얼럿 → 카카오톡 채널 채팅
    @State private var showInquiryAlert = false
    @ObservedObject var container: ClassRegisterContainer
    @Environment(\.dismiss) private var dismiss
    
    @State private var showImageSourceSheet = false
    @State private var showCamera = false
    @State private var showPhotoLibrary = false
    @State private var permissionAlert: MediaPermissionAlertKind?
    /// 드래그 중인 이미지 id (CRC_MO_3 / COC_MO_5 드래그로 순서 변경)
    @State private var draggingImageId: String?
    
    private var isRegularStudioFlow: Bool {
        container.state.selectedClassTypeId == "regular"
    }
    
    /// 원데이/정규 공통 6단계 (정규: 금액정보 화면 폐지 → 운영정보가 마지막 6단계)
    private let totalSteps = 6
    /// 원데이: 이미지=5 / 정규: 이미지=3
    private var currentStep: Int { isRegularStudioFlow ? 3 : 5 }
    private let maxImages = 20
    
    private var canProceed: Bool {
        container.state.classImages.count >= 1
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // 2a: 스티키 헤더 (설명 상단 영역)
            imageSectionHeader
                .padding(.horizontal, 16.ratio())
                .padding(.top, 24.ratio())
                .padding(.bottom, 16.ratio())
                .background(Color.SandBeige)
            
            // 이미지 영역만 스크롤 (그리드 + 드래그 순서 변경)
            ScrollView {
                imageContentWithReorder
                    .padding(.horizontal, 16.ratio())
                    .padding(.bottom, 100)
            }
            .background(Color.SandBeige)
            // 셀 밖에 놓아도 드래그 상태 해제
            .onDrop(of: [.text], isTargeted: nil) { _ in
                draggingImageId = nil
                return true
            }
            
            bottomNavigation
        }
        .background(Color.SandBeige)
        .customNavigationBar(
            title: "이미지 \(container.state.actionWord)",
            trailingTitle: "문의하기",
            onTrailingTap: { handleInquiryTap() }
        )
        .kakaoChannelChatAlert(isPresented: $showInquiryAlert)
        .sheet(isPresented: $showImageSourceSheet) {
            ClassImageSourceSheet(
                onCamera: { didSelectCamera() },
                onGallery: { didSelectGallery() },
                onDismiss: { showImageSourceSheet = false }
            )
        }
        .fullScreenCover(isPresented: $showCamera) {
            ImageCameraPicker(onImagePicked: { data in
                DispatchQueue.main.async {
                    addImageData(data)
                    showCamera = false
                }
            }, onDismiss: { showCamera = false })
        }
        .fullScreenCover(isPresented: $showPhotoLibrary) {
            ImagePhotoLibraryPicker(onImagePicked: { data in
                DispatchQueue.main.async {
                    addImageData(data)
                    showPhotoLibrary = false
                }
            }, onDismiss: { showPhotoLibrary = false })
        }
        .alert(permissionAlert?.title ?? "권한", isPresented: Binding(
            get: { permissionAlert != nil },
            set: { if !$0 { permissionAlert = nil } }
        )) {
            if permissionAlert == .deniedCamera || permissionAlert == .deniedPhotoLibrary {
                Button("설정으로 이동") {
                    openAppSettings()
                    permissionAlert = nil
                }
                Button("취소", role: .cancel) { permissionAlert = nil }
            } else {
                Button("확인") { permissionAlert = nil }
            }
        } message: {
            Text(permissionAlert?.message ?? "")
        }
    }
    
    // MARK: - 2a: 수련원 이미지 등록 헤더 (스티키)
    private var imageSectionHeader: some View {
        VStack(alignment: .leading, spacing: 8.ratio()) {
            Text("수련원 이미지 \(container.state.actionWord)")
                .pretendardFont(.bold, size: 16)
                .foregroundColor(.DarkBlack)
            Text("드래그로 이미지 순서를 변경할 수 있어요.")
                .pretendardFont(.regular, size: 10)
                .foregroundColor(.Info)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    /// 2열 그리드 (피그마 2987-15478 / 2987-15403): 셀 크기 고정으로 찌그러짐 방지
    private var imageContentWithReorder: some View {
        let horizontalPadding = 16.ratio() * 2
        let spacing: CGFloat = 12
        let cellSide = (UIScreen.main.bounds.width - horizontalPadding - spacing) / 2
        let columns = [
            GridItem(.fixed(cellSide), spacing: spacing),
            GridItem(.fixed(cellSide), spacing: spacing)
        ]
        return LazyVGrid(columns: columns, spacing: spacing) {
            ForEach(Array(container.state.classImages.enumerated()), id: \.element.id) { index, item in
                RegisteredImageCell(
                    item: item,
                    isCover: index == 0,
                    onDelete: { container.handleIntent(.removeClassImage(item.id)) }
                )
                .frame(width: cellSide, height: cellSide)
                .opacity(draggingImageId == item.id ? 0.5 : 1)
                // 길게 눌러 끌면 다른 셀 위로 지나갈 때마다 자리가 바뀜 (첫 번째 = 대표 이미지)
                .onDrag {
                    draggingImageId = item.id
                    return NSItemProvider(object: item.id as NSString)
                }
                .onDrop(
                    of: [.text],
                    delegate: ImageReorderDropDelegate(
                        targetId: item.id,
                        draggingId: $draggingImageId,
                        onMove: moveImage
                    )
                )
            }
            if container.state.classImages.count < maxImages {
                Button(action: { showImageSourceSheet = true }) {
                    NewImageAddCell()
                }
                .buttonStyle(.plain)
                .frame(width: cellSide, height: cellSide)
            }
        }
    }
    
    /// 드래그 중인 이미지를 target 위치로 이동
    private func moveImage(_ draggingId: String, to targetId: String) {
        var ids = container.state.classImages.map(\.id)
        guard draggingId != targetId,
              let from = ids.firstIndex(of: draggingId),
              let to = ids.firstIndex(of: targetId) else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            ids.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
            container.handleIntent(.reorderClassImages(ids))
        }
    }
    
    private func addImageData(_ data: Data) {
        guard container.state.classImages.count < maxImages else { return }
        let countBefore = container.state.classImages.count
        container.handleIntent(.addClassImages([data]))
        guard let newId = container.state.classImages.suffix(container.state.classImages.count - countBefore).map(\.id).first else { return }
        Task {
            await container.uploadClassImage(itemId: newId, imageData: data)
        }
    }
    
    private func didSelectCamera() {
        showImageSourceSheet = false
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [self] granted in
                DispatchQueue.main.async {
                    if granted {
                        showCamera = true
                    } else {
                        permissionAlert = .deniedCamera
                    }
                }
            }
        default:
            permissionAlert = .deniedCamera
        }
    }
    
    private func didSelectGallery() {
        showImageSourceSheet = false
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        switch status {
        case .authorized, .limited:
            showPhotoLibrary = true
        case .notDetermined:
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { newStatus in
                DispatchQueue.main.async {
                    if newStatus == .authorized || newStatus == .limited {
                        showPhotoLibrary = true
                    } else {
                        permissionAlert = .deniedPhotoLibrary
                    }
                }
            }
        default:
            permissionAlert = .deniedPhotoLibrary
        }
    }
    
    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
    
    // MARK: - 3: 하단 네비게이션
    private var bottomNavigation: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.gray.opacity(0.3))
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.DarkBlack)
                        .frame(width: geo.size.width * CGFloat(currentStep) / CGFloat(totalSteps))
                }
            }
            .frame(height: 4.ratio())
            .padding(.horizontal, 16.ratio())
            .padding(.bottom, 16.ratio())
            
            HStack(spacing: 12.ratio()) {
                Button(action: { dismiss() }) {
                    Text("이전페이지")
                        .pretendardFont(.medium, size: 15)
                        .foregroundColor(.DarkBlack)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48.ratio())
                        .background(Color.Background)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
                
                NavigationLink {
                    Group {
                        if isRegularStudioFlow {
                            OnedayClassSelectTypeRegisterView(container: container)
                        } else {
                            OnedayClassSetPriceView(container: container)
                        }
                    }
                } label: {
                    Text("계속")
                        .pretendardFont(.medium, size: 15)
                        .foregroundColor(canProceed ? .DarkBlack : .Info)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48.ratio())
                        .background(canProceed ? Color.GheeYellow : Color.Background)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
                .disabled(!canProceed)
            }
            .padding(.horizontal, 16.ratio())
            .padding(.bottom, 24.ratio())
        }
        .background(Color.SandBeige)
    }
    
    private func handleInquiryTap() {
        showInquiryAlert = true
    }
}

// MARK: - 등록된 이미지 셀 (로딩 시 placeholder, 완료 시 이미지 + 삭제)
private struct RegisteredImageCell: View {
    let item: ClassRegisterImageItem
    /// 첫 번째 이미지 = 대표 이미지 ("Cover photo" 라벨)
    var isCover: Bool = false
    let onDelete: () -> Void
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            if item.isLoading {
                LoadingIconView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.Background)
                    .cornerRadius(8)
            } else if let uiImage = UIImage(data: item.imageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                    .aspectRatio(1, contentMode: .fill)
                    .clipped()
                    .cornerRadius(8)
            }
            Button(action: onDelete) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.3), radius: 1)
            }
            .padding(6.ratio())
        }
        .overlay(alignment: .topLeading) {
            if isCover && !item.isLoading {
                Text("Cover photo")
                    .pretendardFont(.medium, size: 10)
                    .foregroundColor(.DarkBlack)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(red: 0.95, green: 0.95, blue: 0.95))
                    .cornerRadius(4)
                    .padding(8)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - 드래그로 이미지 순서 변경
private struct ImageReorderDropDelegate: DropDelegate {
    let targetId: String
    @Binding var draggingId: String?
    let onMove: (String, String) -> Void

    func dropEntered(info: DropInfo) {
        guard let draggingId, draggingId != targetId else { return }
        onMove(draggingId, targetId)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingId = nil
        return true
    }
}

// MARK: - 신규 이미지 등록 셀 (영역 클릭 시 팝업, 사진 셀과 동일 크기)
private struct NewImageAddCell: View {
    var body: some View {
        Image(systemName: "plus.circle.fill")
            .font(.system(size: 32))
            .foregroundColor(.Info)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.CleanWhite)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.Background, lineWidth: 1)
            )
    }
}

// MARK: - 이미지 소스 선택 시트 (모달, 헤더 X 버튼)
struct ClassImageSourceSheet: View {
    let onCamera: () -> Void
    let onGallery: () -> Void
    let onDismiss: () -> Void
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Button(action: onCamera) {
                    HStack {
                        Text("카메라로 촬영하기")
                            .pretendardFont(.medium, size: 16)
                            .foregroundColor(.DarkBlack)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.Info)
                    }
                    .padding(.horizontal, 20.ratio())
                    .padding(.vertical, 16.ratio())
                }
                .buttonStyle(.plain)
                
                Divider()
                    .padding(.leading, 20.ratio())
                
                Button(action: onGallery) {
                    HStack {
                        Text("갤러리에서 불러오기")
                            .pretendardFont(.medium, size: 16)
                            .foregroundColor(.DarkBlack)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.Info)
                    }
                    .padding(.horizontal, 20.ratio())
                    .padding(.vertical, 16.ratio())
                }
                .buttonStyle(.plain)
                
                Spacer()
            }
            .background(Color.CleanWhite)
            .navigationTitle("이미지 등록")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.DarkBlack)
                    }
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        OnedayClassImageRegisterView(container: ClassRegisterContainer())
    }
}
