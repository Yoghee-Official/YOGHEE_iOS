//
//  APIService+MVP.swift
//  YOGHEE
//
//  MVP 1단계에서 새로 연결한 API 모음 (APIService+Auth.swift처럼 경로 문자열로 호출)
//

import Foundation
import Alamofire
import UIKit

extension APIService {

    // MARK: - 공통

    /// 로그인 필수 API용 Authorization 헤더
    func requiredAuthHeaders() async throws -> HTTPHeaders {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        return ["Authorization": "Bearer \(token)"]
    }

    /// 이미지 1장 업로드: Presigned URL 발급(POST /api/image/presign) → PUT 업로드 → imageUrl(전체 URL) 반환
    /// - type: profile, license, class, center, story, review, feed
    func uploadImage(_ image: UIImage, type: String, maxPixel: CGFloat = 1600) async throws -> String {
        let resized = image.resizedForUpload(maxPixel: maxPixel)
        guard let data = resized.jpegData(compressionQuality: 0.85) else { throw APIError.invalidResponse }
        let width = Int(resized.size.width * resized.scale)
        let height = Int(resized.size.height * resized.scale)
        let dto = ImageUploadDto(
            type: type,
            files: [ImageUploadInfoDto(
                fileName: "\(UUID().uuidString).jpg",
                contentType: "image/jpeg",
                width: width,
                height: height,
                fileSize: data.count
            )]
        )
        let response = try await postImagePresign(body: dto)
        guard let file = response.files.first, let imageUrl = file.imageUrl else { throw APIError.invalidResponse }
        try await uploadImageToPresignedUrl(data: data, presignedUrl: file.presignedUrl, contentType: file.contentType)
        return imageUrl
    }

    // MARK: - 프로필 (YMP_MO_1, AB_MO_1, CM_MO_1)

    /// 프로필 이미지 변경 (POST /api/my/profile). imageUrl은 presign 응답의 전체 URL
    func updateProfileImage(imageUrl: String) async throws {
        let parameters = try ImageUpdateDto(imageUrl: imageUrl).asDictionary()
        let _: APIEmptyResponse = try await post(endPoint: "/api/my/profile", parameters: parameters, headers: try await requiredAuthHeaders())
    }
}

// MARK: - Helpers

extension Encodable {
    /// JSON 바디로 보낼 Parameters 변환
    func asDictionary() throws -> Parameters {
        let data = try JSONEncoder().encode(self)
        return (try JSONSerialization.jsonObject(with: data) as? Parameters) ?? [:]
    }
}

extension UIImage {
    /// 긴 변이 maxPixel(px)을 넘으면 비율 유지하며 줄임 (업로드 용량 절감)
    func resizedForUpload(maxPixel: CGFloat) -> UIImage {
        let pixelWidth = size.width * scale
        let pixelHeight = size.height * scale
        let longest = max(pixelWidth, pixelHeight)
        guard longest > maxPixel else { return self }
        let ratio = maxPixel / longest
        let target = CGSize(width: floor(pixelWidth * ratio), height: floor(pixelHeight * ratio))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
