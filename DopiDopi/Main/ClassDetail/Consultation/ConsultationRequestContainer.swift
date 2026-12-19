//
//  ConsultationRequestContainer.swift
//  YOGHEE
//
//  정규수련 상담 예약 흐름 (CD_MO_2 하단 "상담하기" → Alert_16 → CD_MO_2_popup → Alert_17)
//  1. "상담 예약 하시겠습니까?"(Alert_16) 확인 → classId만 보내 POST /api/consultations
//  2. 400 CONSULTATION_PHONE_REQUIRED / CONSULTATION_CONSENT_REQUIRED 이면 전화번호 입력 팝업(CD_MO_2_popup)
//  3. 전화번호 + 개인정보 전달 동의로 다시 호출 → "상담 예약이 완료되었습니다."(Alert_17)
//

import SwiftUI

// MARK: - Intent
enum ConsultationRequestIntent {
    /// 정규수련 하단바 "상담하기" 탭
    case start(classId: String)
    /// Alert_16 확인
    case confirmRequest
    /// 1c 전화번호 입력
    case setPhone(String)
    /// 1d 개인정보 전달 동의 토글
    case toggleAgreement
    /// 1e 등록
    case submitPhone
    /// 팝업·얼럿 닫기
    case dismiss
    case dismissError
}

// MARK: - State
struct ConsultationRequestState: Equatable {
    enum Step: Equatable {
        case idle
        /// Alert_16 상담 예약 하시겠습니까?
        case confirm
        /// CD_MO_2_popup 전화번호 입력
        case phoneForm
        /// Alert_17 상담 예약이 완료되었습니다.
        case completed
    }

    var step: Step = .idle
    var phone: String = ""
    var isAgreed: Bool = false
    var isSubmitting: Bool = false
    var errorMessage: String? = nil
    /// 비로그인 시 로그인 화면
    var showLogin: Bool = false

    /// 숫자만 (서버 형식: 0으로 시작, 9~11자리)
    var phoneDigits: String { phone.filter(\.isNumber) }
    var isPhoneValid: Bool {
        phoneDigits.range(of: #"^0\d{1,2}\d{3,4}\d{4}$"#, options: .regularExpression) != nil
    }
    /// 1e 등록: 1c 미입력 또는 1d 미동의 시 비활성화
    var canSubmit: Bool { isPhoneValid && isAgreed && !isSubmitting }
}

// MARK: - Container
@MainActor
final class ConsultationRequestContainer: ObservableObject {
    @Published private(set) var state = ConsultationRequestState()
    private var classId: String = ""

    func handleIntent(_ intent: ConsultationRequestIntent) {
        switch intent {
        case .start(let classId):
            self.classId = classId
            guard AuthManager.shared.isAuthenticated else {
                state.showLogin = true
                return
            }
            state.step = .confirm
        case .confirmRequest:
            state.step = .idle
            request(phoneNo: nil, privacyConsent: nil)
        case .setPhone(let value):
            state.phone = Self.formatPhone(value)
        case .toggleAgreement:
            state.isAgreed.toggle()
        case .submitPhone:
            guard state.canSubmit else { return }
            request(phoneNo: Self.formatPhone(state.phoneDigits), privacyConsent: true)
        case .dismiss:
            state.step = .idle
            state.phone = ""
            state.isAgreed = false
        case .dismissError:
            state.errorMessage = nil
        }
    }

    func setShowLogin(_ value: Bool) {
        state.showLogin = value
    }

    private func request(phoneNo: String?, privacyConsent: Bool?) {
        state.isSubmitting = true
        Task { @MainActor in
            do {
                try await APIService.shared.requestConsultation(classId: classId, phoneNo: phoneNo, privacyConsent: privacyConsent)
                state.isSubmitting = false
                state.phone = ""
                state.isAgreed = false
                state.step = .completed
            } catch APIError.serverError(_, let errorCode, let message) {
                state.isSubmitting = false
                switch errorCode {
                case "CONSULTATION_PHONE_REQUIRED", "CONSULTATION_CONSENT_REQUIRED":
                    // 전화번호가 없거나 이 요가원에 처음 상담 → 전화번호 입력 팝업
                    state.step = .phoneForm
                default:
                    // 409 CONSULTATION_ALREADY_REQUESTED, 전화번호 형식 오류 등은 서버 문구 그대로 안내
                    state.errorMessage = message
                }
            } catch {
                state.isSubmitting = false
                state.errorMessage = "상담 예약을 하지 못했어요. 잠시 후 다시 시도해 주세요."
            }
        }
    }

    /// 010-1234-5678 형태로 하이픈 자동 입력 (최대 11자리)
    static func formatPhone(_ value: String) -> String {
        let digits = String(value.filter(\.isNumber).prefix(11))
        let count = digits.count
        func part(_ from: Int, _ to: Int) -> String {
            let start = digits.index(digits.startIndex, offsetBy: from)
            let end = digits.index(digits.startIndex, offsetBy: min(to, count))
            return String(digits[start..<end])
        }
        if digits.hasPrefix("02") {
            switch count {
            case 0...2: return digits
            case 3...5: return part(0, 2) + "-" + part(2, count)
            case 6...9: return part(0, 2) + "-" + part(2, count - 4) + "-" + part(count - 4, count)
            default: return part(0, 2) + "-" + part(2, 6) + "-" + part(6, 10)
            }
        }
        switch count {
        case 0...3: return digits
        case 4...7: return part(0, 3) + "-" + part(3, count)
        case 8...10: return part(0, 3) + "-" + part(3, count - 4) + "-" + part(count - 4, count)
        default: return part(0, 3) + "-" + part(3, 7) + "-" + part(7, 11)
        }
    }
}
