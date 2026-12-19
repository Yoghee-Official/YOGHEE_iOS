//
//  ProfileEditView.swift
//  YOGHEE
//
//  Created by 0ofKim on 12/21/25.
//

import SwiftUI
import PhotosUI
import Photos
import UIKit

struct ProfileEditView: View {
    @Environment(\.dismiss) var dismiss
    
    let currentProfileImage: String?
    let onApply: (UIImage?) -> Void
    
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    /// 3b 라디오 버튼이 선택된 최근 사진 (카메라로 찍은 사진이면 nil)
    @State private var selectedAssetId: String?
    @State private var showCamera = false
    @State private var recentPhotos: [PHAsset] = []
    @State private var photoImages: [String: UIImage] = [:] // asset identifier -> UIImage
    @State private var authorizationStatus: PHAuthorizationStatus = .notDetermined
    
    // 줌 관련 상태
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    /// 두 손가락 확대 중에는 드래그 이동을 무시
    @State private var isZooming = false
    
    var body: some View {
        VStack(spacing: 0) {
            // 상단바
            topBar
                .zIndex(1)
            
            // 미리보기 영역
            previewSection
                .frame(height: previewSide)
            
            // 최근항목
            recentPhotosSection
        }
        .background(Color.SandBeige)
        .fullScreenCover(isPresented: $showCamera, onDismiss: {
//            showCamera = false
        }) {
            CameraView { image in
                select(image: image, assetId: nil)
            }
        }
        .onAppear {
            requestPhotoLibraryAccess()
        }
        .onChange(of: selectedItem) { _, newItem in
            Task {
                if let data = try? await newItem?.loadTransferable(type: Data.self),
                   let uiImage = UIImage(data: data) {
                    select(image: uiImage, assetId: nil)
                }
            }
        }
        .debugViewName()
    }
    
    // MARK: - Top Bar
    private var topBar: some View {
        HStack {
            // 취소 버튼
            Button(action: {
                dismiss()
            }) {
                Text("취소")
                    .pretendardFont(.medium, size: 12)
                    .foregroundColor(.DarkBlack)
                    .tracking(-0.408)
            }
            
            Spacer()
            
            // 제목
            Text("프로필 사진 선택")
                .pretendardFont(.bold, size: 20)
                .foregroundColor(.DarkBlack)
            
            Spacer()
            
            // 1b 적용: 미리보기(2a)에 보이는 정방형 영역을 잘라 적용, 선택된 사진 없으면 비활성화
            Button(action: {
                guard let selectedImage else { return }
                onApply(croppedSquareImage(from: selectedImage) ?? selectedImage)
                dismiss()
            }) {
                Text("적용")
                    .pretendardFont(.medium, size: 12)
                    .foregroundColor(selectedImage == nil ? .Info : .MindOrange)
                    .tracking(-0.408)
            }
            .disabled(selectedImage == nil)
        }
        .padding(.horizontal, 16)
        .frame(height: 80)
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Preview Section (2a)

    /// 미리보기 한 변 (정방형 고정 영역)
    private let previewSide: CGFloat = 375
    private let maxScale: CGFloat = 4

    /// 사진은 원본 비율 그대로 두고 정방형 영역 안에서 드래그·확대해 위치를 맞춤.
    /// 원형은 프로필에 이렇게 보인다는 안내용이며, 원 바깥만 흐리게 덮음
    private var previewSection: some View {
        ZStack {
            if let selectedImage {
                positionedImage(selectedImage)
            } else if let currentProfileImage, let url = URL(string: currentProfileImage) {
                AsyncImage(url: url) { image in
                    image
                        .resizable()
                        .scaledToFill()
                } placeholder: {
                    Image("HeaderLogo")
                        .resizable()
                        .scaledToFit()
                }
                .frame(width: previewSide, height: previewSide)
            } else {
                Image("HeaderLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: previewSide, height: previewSide)
            }
        }
        .frame(width: previewSide, height: previewSide)
        .clipped()
        .overlay { circleGuide }
        .contentShape(Rectangle())
        .gesture(SimultaneousGesture(zoomGesture, dragGesture))
        .onTapGesture(count: 2) {
            // 더블 탭으로 확대/원래대로
            withAnimation { setScale(scale > 1 ? 1 : 2) }
            lastOffset = offset
        }
    }

    /// 원형 가이드: 원 안은 그대로, 바깥은 #B3B3B3 50%
    private var circleGuide: some View {
        Rectangle()
            .fill(Color.Info.opacity(0.5))
            .overlay {
                Circle().blendMode(.destinationOut)
            }
            .compositingGroup()
            .allowsHitTesting(false)
    }

    private func positionedImage(_ image: UIImage) -> some View {
        let size = displaySize(of: image, scale: scale)
        return Image(uiImage: image)
            .resizable()
            .frame(width: size.width, height: size.height)
            .offset(offset)
            .frame(width: previewSide, height: previewSide)
    }

    /// 짧은 변이 정방형 영역에 꽉 차는 원본 비율 크기 × 확대 배율
    private func displaySize(of image: UIImage, scale: CGFloat) -> CGSize {
        let shortSide = min(image.size.width, image.size.height)
        guard shortSide > 0 else { return CGSize(width: previewSide, height: previewSide) }
        let ratio = previewSide / shortSide * scale
        return CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
    }

    /// 사진이 정방형 영역을 항상 덮도록 이동 범위 제한
    private func clamped(_ value: CGSize, scale: CGFloat) -> CGSize {
        guard let selectedImage else { return .zero }
        let size = displaySize(of: selectedImage, scale: scale)
        let maxX = max(0, (size.width - previewSide) / 2)
        let maxY = max(0, (size.height - previewSide) / 2)
        return CGSize(
            width: min(max(value.width, -maxX), maxX),
            height: min(max(value.height, -maxY), maxY)
        )
    }

    /// 화면 중앙에 보이던 지점을 유지하며 배율 변경
    private func setScale(_ value: CGFloat) {
        guard selectedImage != nil else { return }
        let newScale = min(max(value, 1), maxScale)
        let ratio = newScale / scale
        scale = newScale
        offset = clamped(CGSize(width: offset.width * ratio, height: offset.height * ratio), scale: newScale)
    }

    private var zoomGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                isZooming = true
                setScale(scale * value / lastScale)
                lastScale = value
            }
            .onEnded { _ in
                lastScale = 1
                lastOffset = offset
                isZooming = false
            }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                guard !isZooming else { return }
                offset = clamped(
                    CGSize(
                        width: lastOffset.width + value.translation.width,
                        height: lastOffset.height + value.translation.height
                    ),
                    scale: scale
                )
            }
            .onEnded { _ in
                lastOffset = offset
            }
    }
    
    // MARK: - Recent Photos Section
    private var recentPhotosSection: some View {
        VStack(spacing: 0) {
            // "최근항목" 레이블
            HStack {
                Text("최근항목")
                    .pretendardFont(.bold, size: 12)
                    .foregroundColor(.DarkBlack)
                    .tracking(-0.408)
                
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(height: 40)
            
            // 구분선
            Rectangle()
                .fill(Color(hex: "EFEDEB"))
                .frame(height: 1)
            
            // 사진 그리드
            ScrollView {
                LazyVGrid(
                    columns: [
                        GridItem(.fixed(125), spacing: 0),
                        GridItem(.fixed(125), spacing: 0),
                        GridItem(.fixed(125), spacing: 0)
                    ],
                    spacing: 0
                ) {
                    // 카메라 버튼
                    Button(action: {
                        showCamera = true
                    }) {
                        cameraButton
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    // 최근 사진들
                    ForEach(recentPhotos, id: \.localIdentifier) { asset in
                        Button(action: {
                            selectAsset(asset)
                        }) {
                            photoGridItem(for: asset)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
        }
    }
    
    // MARK: - Camera Button
    private var cameraButton: some View {
        ZStack {
            Color(hex: "D9D9D9")
            
            VStack(spacing: 0) {
                Text("카메라")
                    .pretendardFont(.bold, size: 16)
                    .foregroundColor(.white)
                Text("촬영 아이콘")
                    .pretendardFont(.bold, size: 16)
                    .foregroundColor(.white)
            }
        }
        .frame(width: 125, height: 125)
        .border(Color.CleanWhite, width: 1)
    }
    
    // MARK: - Photo Grid Item
    private func photoGridItem(for asset: PHAsset) -> some View {
        ZStack(alignment: .topTrailing) {
            // 실제 사진 또는 placeholder
            if let image = photoImages[asset.localIdentifier] {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 125, height: 125)
                    .clipped()
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
                    .frame(width: 125, height: 125)
                    .onAppear {
                        loadThumbnail(for: asset)
                    }
            }

            // 3b 라디오 버튼: 선택된 사진만 활성화, 중복 선택 불가
            radioButton(isSelected: selectedAssetId == asset.localIdentifier)
                .padding(.top, 8)
                .padding(.trailing, 8)
        }
        .frame(width: 125, height: 125)
        .contentShape(Rectangle())
        .border(Color.SandBeige, width: 1)
    }

    /// 28pt 흰색 50% 원 + 1pt 흰 테두리, 선택 시 안쪽 16pt #FFEC73
    private func radioButton(isSelected: Bool) -> some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.5))
            Circle()
                .stroke(Color.white, lineWidth: 1)
            if isSelected {
                Circle()
                    .fill(Color(hex: "FFEC73"))
                    .frame(width: 16, height: 16)
            }
        }
        .frame(width: 28, height: 28)
    }

    // MARK: - Selection

    /// 2c 최근 사진 선택 → 2a 미리보기
    private func selectAsset(_ asset: PHAsset) {
        selectedAssetId = asset.localIdentifier
        loadImage(from: asset) { image in
            // 로드 중 다른 사진을 고른 경우 무시
            guard selectedAssetId == asset.localIdentifier, let image else { return }
            select(image: image, assetId: asset.localIdentifier)
        }
    }

    /// 새 사진 선택 시 줌 상태 초기화
    private func select(image: UIImage, assetId: String?) {
        selectedImage = image
        selectedAssetId = assetId
        scale = 1.0
        lastScale = 1.0
        offset = .zero
        lastOffset = .zero
    }

    /// 2a 정방형 자동 크롭: 미리보기와 같은 배치로 그려 1080px 정사각형으로 만듦 (원형은 노출할 때 씌움)
    @MainActor
    private func croppedSquareImage(from image: UIImage) -> UIImage? {
        let renderer = ImageRenderer(content: positionedImage(image).clipped())
        renderer.scale = 1080 / previewSide
        return renderer.uiImage
    }
    
    // MARK: - Photo Library Methods
    
    /// 사진첩 권한 요청
    private func requestPhotoLibraryAccess() {
        authorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        
        switch authorizationStatus {
        case .notDetermined:
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                DispatchQueue.main.async {
                    authorizationStatus = status
                    if status == .authorized || status == .limited {
                        loadRecentPhotos()
                    }
                }
            }
        case .authorized, .limited:
            loadRecentPhotos()
        case .denied, .restricted:
            break
        @unknown default:
            break
        }
    }
    
    /// 최근 사진들 로드
    private func loadRecentPhotos() {
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        fetchOptions.fetchLimit = 20 // 최대 20개
        
        let assets = PHAsset.fetchAssets(with: .image, options: fetchOptions)
        
        var photos: [PHAsset] = []
        assets.enumerateObjects { asset, _, _ in
            photos.append(asset)
        }
        
        recentPhotos = photos

        // 2a/2b 디폴트: 첫 번째 사진 라디오 버튼 자동 선택
        if selectedImage == nil, selectedAssetId == nil, let first = photos.first {
            selectAsset(first)
        }
    }
    
    /// 썸네일 이미지 로드
    private func loadThumbnail(for asset: PHAsset) {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: CGSize(width: 125, height: 125),
            contentMode: .aspectFill,
            options: options
        ) { image, _ in
            if let image = image {
                DispatchQueue.main.async {
                    photoImages[asset.localIdentifier] = image
                }
            }
        }
    }
    
    /// 전체 해상도 이미지 로드
    private func loadImage(from asset: PHAsset, completion: @escaping (UIImage?) -> Void) {
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isSynchronous = false
        // iCloud에만 있는 사진도 불러오기
        options.isNetworkAccessAllowed = true
        
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: PHImageManagerMaximumSize,
            contentMode: .aspectFill,
            options: options
        ) { image, _ in
            DispatchQueue.main.async {
                completion(image)
            }
        }
    }
}

// MARK: - Camera View
struct CameraView: UIViewControllerRepresentable {
    let onCapture: (UIImage) -> Void
    @Environment(\.dismiss) var dismiss
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.cameraDevice = .rear
        picker.allowsEditing = false
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {
        // No updates needed
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(onCapture: onCapture, dismiss: dismiss)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onCapture: (UIImage) -> Void
        let dismiss: DismissAction
        
        init(onCapture: @escaping (UIImage) -> Void, dismiss: DismissAction) {
            self.onCapture = onCapture
            self.dismiss = dismiss
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                onCapture(image)
            }
            dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            dismiss()
        }
    }
}

#Preview {
    ProfileEditView(
        currentProfileImage: nil,
        onApply: { image in
            print("이미지 선택: \(image != nil)")
        }
    )
}

