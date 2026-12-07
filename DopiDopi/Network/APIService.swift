import Foundation
import Alamofire

// MARK: - API Error
// LocalizedError를 채택해야 `error.localizedDescription`(Error 익시스텐셜로 호출 시)이
// 아래 errorDescription을 실제로 반환한다. 그냥 이름이 같은 프로퍼티(예전엔 localizedDescription)만
// 정의하면 Foundation의 제네릭 NSError 브릿징 메시지가 대신 나가서 이 메시지들이 무시됐었음.
enum APIError: LocalizedError, Equatable {
    case unauthorized
    case tokenExpired
    case networkError(Error)
    case decodingError(Error)
    case invalidResponse
    case notFound
    /// 서버가 4xx/5xx 응답 바디에 담아 내려준 errorMessage (예: "종료 시간은 시작 시간보다 늦어야 합니다.")
    case serverError(statusCode: Int, errorCode: String?, message: String)

    var errorDescription: String? {
        switch self {
        case .unauthorized:
            return "로그인이 필요합니다"
        case .tokenExpired:
            return "토큰이 만료되었습니다"
        case .networkError(let error):
            return "네트워크 오류: \(error.localizedDescription)"
        case .decodingError(let error):
            return "데이터 오류: \(error.localizedDescription)"
        case .invalidResponse:
            return "잘못된 응답입니다"
        case .notFound:
            return "요청한 데이터를 찾을 수 없습니다"
        case .serverError(_, _, let message):
            return message
        }
    }

    static func == (lhs: APIError, rhs: APIError) -> Bool {
        switch (lhs, rhs) {
        case (.unauthorized, .unauthorized),
            (.tokenExpired, .tokenExpired),
            (.invalidResponse, .invalidResponse),
            (.notFound, .notFound):
            return true
        case (.networkError, .networkError),
            (.decodingError, .decodingError):
            // Error 타입은 Equatable이 아니므로 케이스만 비교
            return true
        case (.serverError(let lCode, _, let lMsg), .serverError(let rCode, _, let rMsg)):
            return lCode == rCode && lMsg == rMsg
        default:
            return false
        }
    }
}

// MARK: - Connection Error Kind
/// 화면의 주 데이터를 불러오지 못했을 때 띄울 오류 화면 종류 (피그마 SB_MVP > Error)
/// - service: ER_MO_1 서비스 연결 오류 — 네트워크 끊김·타임아웃·서버 장애 등 "잠시 후 다시 시도"할 상황
/// - page:    ER_MO_2 페이지 연결 오류 — 요청한 데이터가 없음(404). 5초 뒤 홈으로 자동 이동
enum ConnectionErrorKind: Equatable {
    case service
    case page
}

extension Error {
    /// 화면 주 데이터 로드 실패를 오류 화면 종류로 분류한다.
    /// 404가 "빈 상태"를 뜻하는 API(예: 이번 주 피드 없음)는 호출부에서 먼저 걸러야 한다.
    var connectionErrorKind: ConnectionErrorKind {
        if let apiError = self as? APIError, apiError == .notFound {
            return .page
        }
        return .service
    }
}

/// JSON 객체가 아닌 단일 값을 요청 바디로 그대로 전송 (서버 @RequestBody String 대응)
private struct RawBodyEncoding: ParameterEncoding {
    let body: String

    func encode(_ urlRequest: URLRequestConvertible, with parameters: Parameters?) throws -> URLRequest {
        var request = try urlRequest.asURLRequest()
        request.httpBody = Data(body.utf8)
        return request
    }
}

/// 서버 에러 응답 바디 (예: {"code":400,"status":"fail","errorCode":"INVALID_REQUEST","errorMessage":"..."})
/// 일부 API(클래스 상세·피드·카테고리 404 등)는 errorMessage 대신 message 키로 내려준다.
private struct APIErrorBody: Codable {
    let errorCode: String?
    let errorMessage: String?
    let message: String?

    var resolvedMessage: String? { errorMessage ?? message }
}

class APIService {
    static let shared = APIService()
    
    private let baseURL = "https://www.dopidopi.xyz"

    /// GET 요청 타임아웃 (초)
    private static let getRequestTimeout: TimeInterval = 15

    private init() {}
    
    // MARK: - Debug Logging
    private func log(_ message: String) {
        #if DEBUG
        print(message)
        #endif
    }
    
    // MARK: - Token Access (AuthManager에서 관리)
    // 토큰은 AuthManager에서 관리하므로, 여기서는 읽기만 가능
    func getAccessToken() async -> String? {
        return await AuthManager.shared.accessToken
    }
    
    // MARK: - Endpoints
    private enum Endpoint {
        case login
        case main(type: String)
        case categoryClasses(categoryCode: String, sort: String?)
        case addressClasses(regionCode: String, sort: String?)
        case categoryDetail(categoryId: String)
        case notifications(tab: MessageBoxTab, page: Int, size: Int)
        case notificationDetail(notificationId: String)
        case notificationsReadAll(tab: MessageBoxTab)
        case notificationHide(notificationId: String)
        case myPage(role: UserRole)
        case centerList
        case centerDetail(centerId: String)
        case classMapSearch(query: ClassMapSearchQuery)
        case classFavorite(classId: String)
        case favoriteClasses
        case metaCategories
        case imagePresign
        case license
        case classRegister
        case feed
        case classDetail(classId: String)
        case reviews(classId: String)
        case appVersion(platform: String)
        case sessionMembers(sessionId: String, status: String?)
        case sessionAttendance(sessionId: String)
        case cancelLeaderReservation(reservationId: String)
        case myReservations(status: String?, sort: String?)
        case cancelMyReservation(reservationId: String)
        case cancellationPreview(reservationId: String)
        case leaderClasses
        case leaderClass(classId: String)
        case myInfo
        case withdrawal
        case withdrawalCheck
        case faqCategories
        case faqs(target: FaqTarget, category: String)
        case inquiryCategories
        case inquiries(page: Int, size: Int)
        case inquiryCreate
        case leaderMembers(type: String?, page: Int, size: Int)
        case leaderMemberDetail(userUuid: String)
        case leaderMemberTicketsPause(userUuid: String)
        case leaderMemberTicketsResume(userUuid: String)

        var path: String {
            switch self {
            case .login:
                return "/auth/login"
            case .main:
                return "/api/main"
            case .categoryClasses:
                return "/api/class/category"
            case .addressClasses:
                return "/api/class/address"
            case .categoryDetail(let id):
                return "/api/category/\(id)/"
            case .notifications:
                return "/api/notifications"
            case .notificationDetail(let notificationId):
                return "/api/notifications/\(notificationId)"
            case .notificationsReadAll(let tab):
                // PUT 요청은 JSONEncoding으로 바디에 담기므로 쿼리 파라미터는 경로에 직접 붙인다
                return "/api/notifications/read-all?type=\(tab.typeParameter)"
            case .notificationHide(let notificationId):
                return "/api/notifications/\(notificationId)/hide"
            case .myPage(let role):
                switch role {
                case .yogini:
                    return "/api/my"
                case .instructor:
                    return "/api/my/leader"
                }
            case .centerList:
                return "/api/center"
            case .centerDetail(let centerId):
                return "/api/center/\(centerId)"
            case .classMapSearch(let query):
                switch query.type {
                case .oneDay:  return "/api/center/search/one-day"
                case .regular: return "/api/center/search/regular"
                }
            case .classFavorite(let classId):
                return "/api/class/favorite?classId=\(classId)"
            case .favoriteClasses:
                return "/api/my/favorite"
            case .metaCategories:
                return "/api/meta/categories"
            case .imagePresign:
                return "/api/image/presign"
            case .license:
                return "/api/my/license"
            case .classRegister:
                return "/api/class"
            case .feed:
                return "/api/feed"
            case .classDetail(let classId):
                return "/api/class/\(classId)"
            case .reviews(let classId):
                return "/api/review/\(classId)"
            case .appVersion:
                return "/api/app/version"
            case .sessionMembers(let sessionId, _):
                return "/api/leader/sessions/\(sessionId)/members"
            case .sessionAttendance(let sessionId):
                return "/api/leader/sessions/\(sessionId)/attendance"
            case .cancelLeaderReservation(let reservationId):
                return "/api/leader/reservations/\(reservationId)/cancel"
            case .myReservations:
                return "/api/my/reservations"
            case .cancelMyReservation(let reservationId):
                return "/api/my/reservations/\(reservationId)/cancel"
            case .cancellationPreview(let reservationId):
                return "/api/my/reservations/\(reservationId)/cancellation-preview"
            case .leaderClasses:
                return "/api/leader/classes"
            case .myInfo:
                return "/api/my/info"
            case .withdrawal:
                return "/api/my/withdrawal"
            case .withdrawalCheck:
                return "/api/my/withdrawal/check"
            case .leaderClass(let classId):
                return "/api/leader/classes/\(classId)"
            case .faqCategories:
                return "/api/faqs/categories"
            case .faqs:
                return "/api/faqs"
            case .inquiryCategories:
                return "/api/inquiries/categories"
            case .inquiries, .inquiryCreate:
                return "/api/inquiries"
            case .leaderMembers:
                return "/api/leader/members"
            case .leaderMemberDetail(let userUuid):
                return "/api/leader/members/\(userUuid)"
            case .leaderMemberTicketsPause(let userUuid):
                return "/api/leader/members/\(userUuid)/tickets/pause"
            case .leaderMemberTicketsResume(let userUuid):
                return "/api/leader/members/\(userUuid)/tickets/resume"
            }
        }
        
        var parameters: Parameters? {
            switch self {
            case .main(let type):
                return ["type": type]
            case .categoryClasses(let categoryCode, let sort):
                var params: Parameters = ["code": categoryCode]
                if let sort { params["sort"] = sort }
                return params
            case .addressClasses(let regionCode, let sort):
                var params: Parameters = ["code": regionCode]
                if let sort { params["sort"] = sort }
                return params
            case .appVersion(let platform):
                return ["platform": platform]
            case .classMapSearch(let query):
                var params: Parameters = [
                    "swLat": query.bbox.swLat,
                    "swLng": query.bbox.swLng,
                    "neLat": query.bbox.neLat,
                    "neLng": query.bbox.neLng,
                    "sort": "recent"  // 여러 개 노출 시 최근 등록 수련 기준
                ]
                if let keyword = query.keyword { params["keyword"] = keyword }  // 키워드 검색 시만 포함
                if query.todayAvailable { params["todayAvailable"] = true }

                // 배열 파라미터는 콤마 구분 문자열로 전달 (ex. ashtanga,hatha)
                let filter = query.filter
                if !filter.trainingTypeCodes.isEmpty {
                    params["yogaTypes"] = filter.trainingTypeCodes.sorted().joined(separator: ",")
                }
                if !filter.targetCodes.isEmpty {
                    params["targets"] = filter.targetCodes.sorted().joined(separator: ",")
                }
                if !filter.trainingMethodCodes.isEmpty {
                    params["trainingMethods"] = filter.trainingMethodCodes.sorted().joined(separator: ",")
                }
                if !filter.amenityCodes.isEmpty {
                    params["amenityCodes"] = filter.amenityCodes.sorted().joined(separator: ",")
                }
                if !filter.dates.isEmpty {
                    params["dates"] = filter.dates.sorted().joined(separator: ",")
                }
                if filter.isTimeChanged {
                    params["startTime"] = String(format: "%02d:00", filter.startHour)
                    // 24시는 HH:mm 범위를 벗어나므로 23:59로 전달
                    params["endTime"]   = filter.endHour >= 24 ? "23:59" : String(format: "%02d:00", filter.endHour)
                }
                return params
            case .sessionMembers(_, let status):
                if let status { return ["status": status] }
                return nil
            case .myReservations(let status, let sort):
                var params: Parameters = [:]
                if let status { params["status"] = status }
                if let sort { params["sort"] = sort }
                return params.isEmpty ? nil : params
            case .notifications(let tab, let page, let size):
                return [
                    "type": tab.typeParameter,
                    "readStatus": tab.readStatusParameter,
                    "page": page,
                    "size": size
                ]
            case .faqs(let target, let category):
                return ["target": target.rawValue, "category": category]
            case .inquiries(let page, let size):
                return ["page": page, "size": size]
            case .leaderMembers(let type, let page, let size):
                var params: Parameters = ["page": page, "size": size]
                if let type { params["type"] = type }
                return params
            case .login,.classFavorite, .favoriteClasses, .metaCategories, .categoryDetail, .notificationDetail, .notificationsReadAll, .notificationHide, .myPage, .centerList, .centerDetail, .imagePresign, .license, .classRegister, .feed, .classDetail, .reviews, .sessionAttendance, .cancelLeaderReservation, .cancelMyReservation, .cancellationPreview, .leaderClasses, .leaderClass, .myInfo, .withdrawal, .withdrawalCheck, .faqCategories, .inquiryCategories, .inquiryCreate, .leaderMemberDetail, .leaderMemberTicketsPause, .leaderMemberTicketsResume:
                return nil
            }
        }
    }
    
    // MARK: - API Methods
    
    /// 로그인
//    func login(userId: String, password: String) async throws -> LoginResponse {
//        let endpoint = Endpoint.login
//        let parameters: Parameters = [
//            "userId": userId,
//            "password": password
//        ]
//        
//        let response: LoginResponse = try await post(endPoint: endpoint.path, parameters: parameters)
//        
//        // AuthManager에 토큰 저장
//        await MainActor.run {
//            AuthManager.shared.accessToken = response.data.accessToken
//            AuthManager.shared.refreshToken = response.data.refreshToken
//        }
//        
//        return response
//    }
    
    /// 메인 데이터 조회
    /// - 비로그인도 조회 가능. 토큰이 있으면 개인화 데이터를 위해 Authorization 헤더 포함
    func getMainData(type: String) async throws -> MainResponse {
        let endpoint = Endpoint.main(type: type)
        var headers: HTTPHeaders? = nil
        if let token = await getAccessToken() {
            headers = ["Authorization": "Bearer \(token)"]
        }
        return try await get(endPoint: endpoint.path, parameters: endpoint.parameters, headers: headers)
    }
    
    /// 카테고리별 클래스 조회 (하루수련 - /api/class/category)
    func getCategoryClasses(categoryCode: String, sort: String? = nil) async throws -> [CategoryClassDTO] {
        let endpoint = Endpoint.categoryClasses(categoryCode: categoryCode, sort: sort)
        let response: CategoryClassResponse = try await get(endPoint: endpoint.path, parameters: endpoint.parameters)
        return response.data
    }

    /// 지도 수련 검색 (하루수련: /api/center/search/one-day, 정규수련: /api/center/search/regular)
    /// - 토큰이 있으면 isFavorite이 채워지므로 선택적으로 Authorization 헤더 포함
    func searchClassMap(query: ClassMapSearchQuery) async throws -> [ClassMapMarkerDTO] {
        let endpoint = Endpoint.classMapSearch(query: query)
        var headers: HTTPHeaders?
        if let token = await getAccessToken() {
            headers = ["Authorization": "Bearer \(token)"]
        }
        let response: ClassMapMarkerResponse = try await get(endPoint: endpoint.path, parameters: endpoint.parameters, headers: headers)
        return response.data
    }

    /// 좋아요한 클래스 전체 목록 (GET /api/my/favorite). 수련 저장 목록(BM_MO_1) 화면 데이터.
    func getFavoriteClasses() async throws -> [FavoriteClassDTO] {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let response: FavoriteClassListResponse = try await get(endPoint: Endpoint.favoriteClasses.path, parameters: nil, headers: headers)
        return response.data
    }

    /// 카테고리 마스터 목록 (GET /api/meta/categories). 인증 불필요. 캐시는 CategoryMetaStore 사용
    func getMetaCategories() async throws -> [CategoryMetaDTO] {
        let response: CategoryMetaResponse = try await get(endPoint: Endpoint.metaCategories.path, parameters: nil, headers: nil)
        return response.data
    }

    /// 수련 찜/찜 해제 토글 (POST /api/class/favorite?classId=)
    /// 요청 바디(Class ID 문자열)가 필수 — 바디 없이 보내면 400 INVALID_REQUEST
    func toggleClassFavorite(classId: String) async throws {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let endpoint = Endpoint.classFavorite(classId: classId)
        let _: APIEmptyResponse = try await request(
            method: .post,
            endPoint: endpoint.path,
            encoding: RawBodyEncoding(body: classId),
            headers: headers
        )
    }

    /// 지역별 클래스 조회 (정규수련 - /api/class/address)
    func getAddressClasses(regionCode: String, sort: String? = nil) async throws -> [CategoryClassDTO] {
        let endpoint = Endpoint.addressClasses(regionCode: regionCode, sort: sort)
        let response: CategoryClassResponse = try await get(endPoint: endpoint.path, parameters: endpoint.parameters)
        return response.data
    }
    
    /// 카테고리 상세 조회 (추후 개발 예정)
    func getCategoryDetail(categoryId: String) async throws -> MainResponse {
        let endpoint = Endpoint.categoryDetail(categoryId: categoryId)
        return try await get(endPoint: endpoint.path, parameters: endpoint.parameters)
    }

    /// 앱 버전 정보 조회
    func getAppVersion(platform: String) async throws -> AppVersionResponse {
        let endpoint = Endpoint.appVersion(platform: platform)
        return try await get(endPoint: endpoint.path, parameters: endpoint.parameters)
    }
    
    /// 메세지함 목록 조회 (GET /api/notifications). 접힌 카드용 정보만 내려오고 본문은 상세조회로 받는다.
    func getNotifications(tab: MessageBoxTab, page: Int, size: Int = 20) async throws -> NotificationListDTO {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let endpoint = Endpoint.notifications(tab: tab, page: page, size: size)
        let response: NotificationAPIResponse<NotificationListDTO> = try await get(endPoint: endpoint.path, parameters: endpoint.parameters, headers: headers)
        return response.data
    }

    /// 메세지 상세 조회 (GET /api/notifications/{notificationId}). 성공 시 서버에서 자동 읽음 처리된다.
    func getNotificationDetail(notificationId: String) async throws -> NotificationDetailDTO {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let response: NotificationAPIResponse<NotificationDetailDTO> = try await get(endPoint: Endpoint.notificationDetail(notificationId: notificationId).path, headers: headers)
        return response.data
    }

    /// 현재 탭의 미확인 메세지 모두 읽음 (PUT /api/notifications/read-all?type=)
    func readAllNotifications(tab: MessageBoxTab) async throws -> NotificationReadAllDTO {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let response: NotificationAPIResponse<NotificationReadAllDTO> = try await put(endPoint: Endpoint.notificationsReadAll(tab: tab).path, headers: headers)
        return response.data
    }

    /// 메세지 삭제 (PUT /api/notifications/{notificationId}/hide). 실제 삭제가 아니라 내 메세지함에서 숨김 처리.
    func hideNotification(notificationId: String) async throws {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let _: APIEmptyResponse = try await put(endPoint: Endpoint.notificationHide(notificationId: notificationId).path, headers: headers)
    }
    
    /// 마이페이지 데이터 조회
    func getMyPageData(for role: UserRole) async throws -> MyPageResponse {
        let endpoint = Endpoint.myPage(role: role)
        
        // AuthManager에서 토큰 가져오기
        guard let token = await getAccessToken() else {
            throw APIError.unauthorized
        }
        
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        
        log("📡 마이페이지 데이터 요청 - Role: \(role.displayName)")
        log("🌐 Endpoint: \(endpoint.path)")
        
        return try await get(endPoint: endpoint.path, parameters: endpoint.parameters, headers: headers)
    }
    
    /// 요가원 정보 목록 조회 (인증된 사용자가 등록한 요가원)
    func getCenterList() async throws -> [CenterBaseDTO] {
        guard let token = await getAccessToken() else {
            throw APIError.unauthorized
        }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let response: CenterListResponse = try await get(endPoint: Endpoint.centerList.path, parameters: nil, headers: headers)
        return response.data
    }

    /// 요가원 상세 조회 (GET /api/center/{centerId}). 위경도·amenityCodes 포함.
    /// 스웨거 문서상 성공 응답 스키마가 다른 엔드포인트와 달리 {code,status,data} 래핑 없이
    /// CenterDetailDto를 바로 반환하는 것으로 보이나, 이 앱의 다른 API는 전부 래핑돼 있어
    /// 실제 운영 응답이 어느 쪽이든 안전하게 디코딩되도록 CenterDetailResponse가 두 형태 모두 시도한다.
    func getCenterDetail(centerId: String) async throws -> CenterDetailDto {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let response: CenterDetailResponse = try await get(endPoint: Endpoint.centerDetail(centerId: centerId).path, parameters: nil, headers: headers)
        return response.data
    }

    /// 요가원 정보 신규 등록 (POST /api/center). 도로명/지번은 둘 중 하나만 있어도 됨.
    func registerCenter(body: NewCenterDto) async throws -> NewCenterResponse {
        guard let token = await getAccessToken() else {
            throw APIError.unauthorized
        }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let data = try JSONEncoder().encode(body)
        guard let parameters = try JSONSerialization.jsonObject(with: data) as? Parameters else {
            throw APIError.invalidResponse
        }
        return try await post(endPoint: Endpoint.centerList.path, parameters: parameters, headers: headers)
    }
    
    /// 요가원 정보 수정 (PUT /api/center/{centerId}). 화면에 표시된 최종값 전체를 보낸다.
    func updateCenter(centerId: String, body: UpdateCenterRequestDto) async throws {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let data = try JSONEncoder().encode(body)
        guard let parameters = try JSONSerialization.jsonObject(with: data) as? Parameters else { throw APIError.invalidResponse }
        let _: APIEmptyResponse = try await put(endPoint: Endpoint.centerDetail(centerId: centerId).path, parameters: parameters, headers: headers)
    }

    /// 요가원 삭제 (DELETE /api/center/{centerId}). 등록된 수련이 있으면 409(CENTER_DELETE_NOT_ALLOWED).
    func deleteCenter(centerId: String) async throws {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let _: APIEmptyResponse = try await delete(endPoint: Endpoint.centerDetail(centerId: centerId).path, headers: headers)
    }
    
    /// 이미지 업로드용 Presigned URL 발급 (POST /api/image/presign). bucket "class" 등. 응답은 { code, status, data: { type, files } } 형태.
    func postImagePresign(body: ImageUploadDto) async throws -> ImagePresignResponse {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let data = try JSONEncoder().encode(body)
        guard let parameters = try JSONSerialization.jsonObject(with: data) as? Parameters else { throw APIError.invalidResponse }
        let response: ImagePresignApiResponse = try await post(endPoint: Endpoint.imagePresign.path, parameters: parameters, headers: headers)
        return response.data
    }
    
    /// Presigned URL로 이미지 바이너리 PUT 업로드 (S3/오브젝트 스토리지)
    func uploadImageToPresignedUrl(data: Data, presignedUrl: String, contentType: String) async throws {
        guard let url = URL(string: presignedUrl) else { throw APIError.invalidResponse }
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        // body는 uploadTask(with:from: data)로 전달되므로 httpBody 설정하면 안 됨
        _ = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            URLSession.shared.uploadTask(with: request, from: data) { _, response, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                    continuation.resume(throwing: APIError.invalidResponse)
                    return
                }
                continuation.resume()
            }.resume()
        }
    }
    
    /// 클래스 상세 조회 (GET /api/class/{classId})
    func getClassDetail(classId: String) async throws -> ClassDetailResponse {
        let endpoint = Endpoint.classDetail(classId: classId)
        return try await get(endPoint: endpoint.path, parameters: nil)
    }

    /// 이번 주 눈요기 피드 조회 (GET /api/feed)
    func getFeed() async throws -> FeedResponse {
        guard let token = await getAccessToken() else {
            throw APIError.unauthorized
        }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        return try await get(endPoint: Endpoint.feed.path, parameters: nil, headers: headers)
    }

    /// 수련 기록 목록 조회 (GET /api/review/{classId}?page=&sort=&visibility=)
    /// - visibility: nil = 전체, PRIVATE = 나만 보기, INSTRUCTOR = 지도자만 보기 (PUBLIC을 보내면 400)
    /// - 토큰은 선택. 로그인 상태면 내가 쓴 기록·(지도자일 때) 지도자만 보기 기록까지 내려온다
    func getReviews(classId: String, page: Int, sort: String, visibility: String? = nil) async throws -> ReviewPageResponse {
        let endpoint = Endpoint.reviews(classId: classId)
        var parameters: Parameters = ["page": page, "sort": sort]
        if let visibility { parameters["visibility"] = visibility }
        var headers: HTTPHeaders? = nil
        if let token = await getAccessToken() {
            headers = ["Authorization": "Bearer \(token)"]
        }
        return try await get(endPoint: endpoint.path, parameters: parameters, headers: headers)
    }

    /// 자격증 인증 등록 (POST /api/my/license). imageUrl은 /api/image/presign 응답의 imageUrl(전체 URL)을 그대로 전달한다.
    func postLicenseVerification(imageUrl: String) async throws -> LicenseVerifyResponse {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let body = ImageUpdateDto(imageUrl: imageUrl)
        let data = try JSONEncoder().encode(body)
        guard let parameters = try JSONSerialization.jsonObject(with: data) as? Parameters else { throw APIError.invalidResponse }
        return try await post(endPoint: Endpoint.license.path, parameters: parameters, headers: headers)
    }

    /// 클래스 등록 (POST /api/class)
    func postRegisterClass(body: ClassRegisterRequestDto) async throws -> ClassRegisterResponse {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let data = try JSONEncoder().encode(body)
        guard let parameters = try JSONSerialization.jsonObject(with: data) as? Parameters else { throw APIError.invalidResponse }
        return try await post(endPoint: Endpoint.classRegister.path, parameters: parameters, headers: headers)
    }

    /// 세션 예약 회원 조회 (GET /api/leader/sessions/{sessionId}/members). 출석체크 바텀시트 데이터.
    func getSessionMembers(sessionId: String, status: String? = nil) async throws -> LeaderSessionMembersResponse {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let endpoint = Endpoint.sessionMembers(sessionId: sessionId, status: status)
        return try await get(endPoint: endpoint.path, parameters: endpoint.parameters, headers: headers)
    }

    /// 예약 회원 출석·결석 처리 (POST /api/leader/sessions/{sessionId}/attendance)
    func updateAttendance(sessionId: String, reservationIds: [String], status: AttendanceStatus) async throws {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let body = UpdateAttendanceRequestDTO(reservationIds: reservationIds, status: status.rawValue)
        let data = try JSONEncoder().encode(body)
        guard let parameters = try JSONSerialization.jsonObject(with: data) as? Parameters else { throw APIError.invalidResponse }
        let _: APIEmptyResponse = try await post(endPoint: Endpoint.sessionAttendance(sessionId: sessionId).path, parameters: parameters, headers: headers)
    }

    /// 지도자의 수강생 예약 취소 (POST /api/leader/reservations/{reservationId}/cancel). 전액 환불 처리됨.
    func cancelLeaderReservation(reservationId: String, reason: String? = nil) async throws {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let body = CancelReservationRequestDTO(reason: reason)
        let data = try JSONEncoder().encode(body)
        guard let parameters = try JSONSerialization.jsonObject(with: data) as? Parameters else { throw APIError.invalidResponse }
        let _: APIEmptyResponse = try await post(endPoint: Endpoint.cancelLeaderReservation(reservationId: reservationId).path, parameters: parameters, headers: headers)
    }

    /// 요기니 예약 내역 조회 (GET /api/my/reservations). 내역 보기(RC_MO_1) 화면 데이터.
    /// - status: UPCOMING / COMPLETED / CANCELLED (생략 시 전체), sort: recent / paid / reserved (생략 시 수업 시작 시각 순)
    func getMyReservations(status: String? = nil, sort: String? = nil) async throws -> [ReservationDTO] {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let endpoint = Endpoint.myReservations(status: status, sort: sort)
        let response: MyReservationListResponse = try await get(endPoint: endpoint.path, parameters: endpoint.parameters, headers: headers)
        return response.data
    }

    /// 요기니 예약 취소 예상 환불 조회 (GET /api/my/reservations/{reservationId}/cancellation-preview). 취소 요청(CL_MO_1) 환불정보.
    /// 저장된 환불 정책과 수련 시작까지 남은 시간 기준 계산값이며, 실제 취소 시 서버가 다시 계산함
    func getCancellationPreview(reservationId: String) async throws -> CancellationPreviewDTO {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let response: NotificationAPIResponse<CancellationPreviewDTO> = try await get(endPoint: Endpoint.cancellationPreview(reservationId: reservationId).path, headers: headers)
        return response.data
    }

    /// 요기니 예약 취소·환불 (POST /api/my/reservations/{reservationId}/cancel). 서버가 환불 정책을 다시 계산해 환불함.
    /// 취소 요청(CL_MO_1) 화면의 Alert_14 "확인"에서 취소 사유(reason)와 함께 호출
    @discardableResult
    func cancelMyReservation(reservationId: String, reason: String? = nil) async throws -> CancelReservationResultDTO {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let body = CancelReservationRequestDTO(reason: reason)
        let data = try JSONEncoder().encode(body)
        guard let parameters = try JSONSerialization.jsonObject(with: data) as? Parameters else { throw APIError.invalidResponse }
        let response: NotificationAPIResponse<CancelReservationResultDTO> = try await post(endPoint: Endpoint.cancelMyReservation(reservationId: reservationId).path, parameters: parameters, headers: headers)
        return response.data
    }
    
    /// 지도자가 개설한 수련 목록 (GET /api/leader/classes). 개설한 수련 목록(OC_MO_1) 화면 데이터.
    func getLeaderClasses() async throws -> [LeaderClassDTO] {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let response: LeaderClassListResponse = try await get(endPoint: Endpoint.leaderClasses.path, parameters: nil, headers: headers)
        return response.data
    }

    /// 개설한 수련 삭제 (DELETE /api/leader/classes/{classId}). 이용권 구매·예약·결제·리뷰·공지 이력이 있으면 409(CLASS_DELETE_NOT_ALLOWED).
    func deleteLeaderClass(classId: String) async throws {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let _: APIEmptyResponse = try await delete(endPoint: Endpoint.leaderClass(classId: classId).path, headers: headers)
    }
    
    /// 개인정보 조회 (GET /api/my/info). 회원정보관리(MI_MO_1) 진입 시 호출.
    func getMyInfo() async throws -> MyInfoDto {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let response: MyInfoResponse = try await get(endPoint: Endpoint.myInfo.path, parameters: nil, headers: headers)
        return response.data
    }

    /// FAQ 카테고리 칩 목록 (GET /api/faqs/categories). FAQ(CS_MO_1) 3a. 비로그인 조회 가능.
    func getFaqCategories() async throws -> [FaqCategoryDto] {
        let response: FaqListResponse<FaqCategoryDto> = try await get(endPoint: Endpoint.faqCategories.path)
        return response.data
    }

    /// 대상·카테고리별 FAQ 목록 (GET /api/faqs?target=&category=). FAQ(CS_MO_1) 3b. 항목이 없으면 빈 배열.
    func getFaqs(target: FaqTarget, category: String) async throws -> [FaqDto] {
        let endpoint = Endpoint.faqs(target: target, category: category)
        let response: FaqListResponse<FaqDto> = try await get(endPoint: endpoint.path, parameters: endpoint.parameters)
        return response.data
    }

    /// 문의 유형 목록 (GET /api/inquiries/categories). 나의 문의(CS_MO_2) 4a 드롭다운.
    func getInquiryCategories() async throws -> [InquiryCategoryDto] {
        var headers: HTTPHeaders?
        if let token = await getAccessToken() {
            headers = ["Authorization": "Bearer \(token)"]
        }
        let response: InquiryCategoryResponse = try await get(endPoint: Endpoint.inquiryCategories.path, headers: headers)
        return response.data
    }

    /// 1:1 문의 등록 (POST /api/inquiries). 나의 문의(CS_MO_2) 4c 문의 등록.
    /// 접수완료(RECEIVED) 상태로 저장되며, 답변이 등록되면 메시지함으로 안내된다.
    func createInquiry(body: InquiryCreateDto) async throws {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let data = try JSONEncoder().encode(body)
        guard let parameters = try JSONSerialization.jsonObject(with: data) as? Parameters else { throw APIError.invalidResponse }
        let _: APIEmptyResponse = try await post(endPoint: Endpoint.inquiryCreate.path, parameters: parameters, headers: headers)
    }

    /// 지도자 수강생 목록 (GET /api/leader/members). 회원 조회(SM_MO_1) 화면 데이터.
    /// - type: O(하루수련) / R(정규수련), 생략 시 전체
    func getLeaderMembers(type: String?, page: Int, size: Int = 20) async throws -> LeaderMemberPageDTO {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let endpoint = Endpoint.leaderMembers(type: type, page: page, size: size)
        let response: LeaderMemberPageResponse = try await get(endPoint: endpoint.path, parameters: endpoint.parameters, headers: headers)
        return response.data
    }

    /// 지도자 수강생 상세 (GET /api/leader/members/{userUuid}). 수강권 정지·재개할 요가원(tickets[].centerId) 확인용.
    func getLeaderMemberDetail(userUuid: String) async throws -> LeaderMemberDetailDTO {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let response: LeaderMemberDetailResponse = try await get(endPoint: Endpoint.leaderMemberDetail(userUuid: userUuid).path, headers: headers)
        return response.data
    }

    /// 회원 수강권 정지 (POST /api/leader/members/{userUuid}/tickets/pause). SM_MO_1 더보기 > 수강권 정지.
    /// centerId 요가원에서 본인이 개설한 정규수련의 사용 중(ACTIVE) 수강권을 모두 정지한다. 다른 요가원 수강권은 그대로.
    func pauseMemberTickets(userUuid: String, centerId: String) async throws {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let _: APIEmptyResponse = try await post(endPoint: Endpoint.leaderMemberTicketsPause(userUuid: userUuid).path, parameters: ["centerId": centerId], headers: headers)
    }

    /// 회원 수강권 재개 (POST /api/leader/members/{userUuid}/tickets/resume). SM_MO_1 더보기 > 수강권 재개.
    /// centerId 요가원의 정지된 수강권만 재개하고, 정지한 날부터 오늘까지의 일수만큼 만료일이 연장된다.
    func resumeMemberTickets(userUuid: String, centerId: String) async throws {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let _: APIEmptyResponse = try await post(endPoint: Endpoint.leaderMemberTicketsResume(userUuid: userUuid).path, parameters: ["centerId": centerId], headers: headers)
    }

    /// 나의 문의함 (GET /api/inquiries?page=&size=). 최신순 Page<InquiryDto>, 답변이 있으면 answer 포함.
    func getMyInquiries(page: Int, size: Int = 20) async throws -> InquiryPageDto {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let endpoint = Endpoint.inquiries(page: page, size: size)
        let response: InquiryPageResponse = try await get(endPoint: endpoint.path, parameters: endpoint.parameters, headers: headers)
        return response.data
    }

    /// 개인정보 변경 (PUT /api/my/info). 회원정보관리(MI_MO_1) 1c 저장하기.
    /// 전달된(null이 아닌) 필드만 변경되며, 이메일·휴대폰번호 중복 시 409.
    func updateMyInfo(body: UpdateUserInfoDto) async throws {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let data = try JSONEncoder().encode(body)
        guard let parameters = try JSONSerialization.jsonObject(with: data) as? Parameters else { throw APIError.invalidResponse }
        let _: APIEmptyResponse = try await put(endPoint: Endpoint.myInfo.path, parameters: parameters, headers: headers)
    }
    
    /// 회원 탈퇴 가능 여부 확인 (GET /api/my/withdrawal/check). 예정 예약·처리 중 결제·소유 센터가 있으면 탈퇴 불가.
    /// 조회만 하므로 실제 탈퇴는 일어나지 않는다.
    func checkWithdrawal() async throws -> WithdrawalCheckResponseDto {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)"]
        let response: WithdrawalCheckResponse = try await get(endPoint: Endpoint.withdrawalCheck.path, parameters: nil, headers: headers)
        return response.data
    }

    /// ⚠️ 회원 탈퇴 (POST /api/my/withdrawal). 개인정보 익명화 + 액세스/리프레시 토큰 폐기. 되돌릴 수 없음.
    func withdraw(body: WithdrawalRequestDto) async throws -> WithdrawalResponseDto {
        guard let token = await getAccessToken() else { throw APIError.unauthorized }
        let headers: HTTPHeaders = ["Authorization": "Bearer \(token)", "Content-Type": "application/json"]
        let data = try JSONEncoder().encode(body)
        guard let parameters = try JSONSerialization.jsonObject(with: data) as? Parameters else { throw APIError.invalidResponse }
        let response: WithdrawalResponse = try await post(endPoint: Endpoint.withdrawal.path, parameters: parameters, headers: headers)
        return response.data
    }
    
    // MARK: - Internal Methods
    
    /// 공통 요청 처리 메서드
    /// 인증이 필요한 요청(Authorization 헤더 포함)이 401(토큰 만료)을 받으면
    /// 토큰을 갱신한 뒤 새 토큰으로 같은 요청을 1회 재시도한다.
    /// 재시도 후에도 실패하면 그대로 에러를 던진다(무한 재시도 방지).
    private func request<T: Codable>(
        method: HTTPMethod,
        endPoint: String,
        parameters: Parameters? = nil,
        encoding: ParameterEncoding = URLEncoding.default,
        headers: HTTPHeaders? = nil,
        isRetryAfterRefresh: Bool = false
    ) async throws -> T {
        do {
            return try await performRequest(
                method: method,
                endPoint: endPoint,
                parameters: parameters,
                encoding: encoding,
                headers: headers
            )
        } catch APIError.tokenExpired where !isRetryAfterRefresh && headers?["Authorization"] != nil {
            log("🔄 401 감지 - 토큰 갱신 후 재시도합니다")

            switch await AuthManager.shared.ensureValidToken() {
            case .refreshed:
                break
            case .rejected:
                log("❌ 토큰 갱신 실패 - 재시도하지 않습니다")
                throw APIError.tokenExpired
            case .failed(let refreshError):
                // 서버/네트워크 일시 오류: 로그인 만료가 아니므로 tokenExpired 대신 원래 에러를 전달한다.
                // → 화면에서는 로그인 시트가 아닌 일반 에러(재시도 안내)로 처리된다.
                log("⚠️ 토큰 갱신 일시 실패 - 재시도하지 않고 에러를 전달합니다")
                throw refreshError
            }

            guard let newToken = await getAccessToken() else {
                log("❌ 갱신 후 토큰이 없습니다 - 재시도하지 않습니다")
                throw APIError.tokenExpired
            }

            var refreshedHeaders = headers ?? HTTPHeaders()
            refreshedHeaders["Authorization"] = "Bearer \(newToken)"

            return try await request(
                method: method,
                endPoint: endPoint,
                parameters: parameters,
                encoding: encoding,
                headers: refreshedHeaders,
                isRetryAfterRefresh: true
            )
        }
    }

    /// 실제 네트워크 요청을 수행하는 메서드 (Alamofire 호출부)
    private func performRequest<T: Codable>(
        method: HTTPMethod,
        endPoint: String,
        parameters: Parameters? = nil,
        encoding: ParameterEncoding = URLEncoding.default,
        headers: HTTPHeaders? = nil
    ) async throws -> T {
        let url = baseURL + endPoint
        
        log("🌐 API 호출 시작 (\(method.rawValue))")
        log("URL: \(url)")
        log("Parameters: \(parameters ?? [:])")
        log("Headers: \(headers ?? [:])")
        
        return try await withCheckedThrowingContinuation { continuation in
            AF.request(url, method: method, parameters: parameters, encoding: encoding, headers: headers) { urlRequest in
                // 조회(GET)는 기본 60초 대신 15초 안에 응답이 없으면 실패 처리해 서비스 연결 오류 화면을 빨리 보여준다.
                // POST/PUT/DELETE는 서버에서 처리됐는데 앱만 타임아웃 나는 중복 요청 위험이 있어 기본값 유지.
                if method == .get {
                    urlRequest.timeoutInterval = Self.getRequestTimeout
                }
            }
                .validate()
                .responseData { [weak self] response in
                    self?.log("📡 API 응답 받음")
                    self?.log("Status Code: \(response.response?.statusCode ?? 0)")
                    self?.log("Response Data: \(String(data: response.data ?? Data(), encoding: .utf8) ?? "No data")")
                    
                    switch response.result {
                    case .success(let data):
                        do {
                            let decodedValue = try JSONDecoder().decode(T.self, from: data)
                            self?.log("✅ 디코딩 성공")
                            continuation.resume(returning: decodedValue)
                        } catch {
                            self?.log("❌ 디코딩 실패: \(error)")
                            continuation.resume(throwing: APIError.decodingError(error))
                        }
                    case .failure(let error):
                        self?.log("❌ 네트워크 에러: \(error)")
                        
                        if let statusCode = response.response?.statusCode {
                            if statusCode == 401 {
                                self?.log("⚠️ 401 Unauthorized - 토큰 만료")
                                continuation.resume(throwing: APIError.tokenExpired)
                            } else if statusCode == 404 {
                                self?.log("⚠️ 404 Not Found")
                                continuation.resume(throwing: APIError.notFound)
                            } else if let data = response.data,
                                      let body = try? JSONDecoder().decode(APIErrorBody.self, from: data),
                                      let message = body.resolvedMessage {
                                self?.log("⚠️ 서버 에러 메시지: \(message)")
                                continuation.resume(throwing: APIError.serverError(statusCode: statusCode, errorCode: body.errorCode, message: message))
                            } else {
                                continuation.resume(throwing: APIError.networkError(error))
                            }
                        } else {
                            continuation.resume(throwing: APIError.networkError(error))
                        }
                    }
                }
        }
    }
    
    /// GET 요청을 위한 기본 메서드 (Extension에서도 사용 가능)
    func get<T: Codable>(endPoint: String, parameters: Parameters? = nil, headers: HTTPHeaders? = nil) async throws -> T {
        return try await request(method: .get, endPoint: endPoint, parameters: parameters, headers: headers)
    }
    
    /// POST 요청을 위한 기본 메서드
    func post<T: Codable>(endPoint: String, parameters: Parameters? = nil, headers: HTTPHeaders? = nil) async throws -> T {
        return try await request(method: .post, endPoint: endPoint, parameters: parameters, encoding: JSONEncoding.default, headers: headers)
    }

    /// PUT 요청을 위한 기본 메서드
    func put<T: Codable>(endPoint: String, parameters: Parameters? = nil, headers: HTTPHeaders? = nil) async throws -> T {
        return try await request(method: .put, endPoint: endPoint, parameters: parameters, encoding: JSONEncoding.default, headers: headers)
    }

    /// DELETE 요청을 위한 기본 메서드
    func delete<T: Codable>(endPoint: String, parameters: Parameters? = nil, headers: HTTPHeaders? = nil) async throws -> T {
        return try await request(method: .delete, endPoint: endPoint, parameters: parameters, headers: headers)
    }
}

