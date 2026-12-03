//
//  ReservationCancelContainer.swift
//  YOGHEE
//
//  내역 보기(RC_MO_1) "예약 및 결제 취소하기" → Alert_13 확인 → 취소 요청 (CL_MO_1)
//  MVP는 하루수련만 결제가 있어 하루수련 예약만 진입한다
//

import SwiftUI

// MARK: - Intent
enum ReservationCancelIntent {
    /// 3a 환불정보 (예상 환불 금액) 조회
    case load
    /// 2b 취소 사유 드롭다운 열기/닫기
    case toggleReasonDropdown
    case selectReason(ReservationCancelReason)
    /// 3b 주문 취소, 결제 서비스 이용 동의
    case toggleAgreement
    /// 3d 취소 요청 → Alert_14
    case tapCancelRequest
    /// Alert_14 닫기
    case dismissConfirmAlert
    /// Alert_14 확인 → 실제 취소·환불
    case confirmCancel
    case dismissMessage
}

// MARK: - State
struct ReservationCancelState: Equatable {
    /// 2a 수련 유닛 + 3a 결제 일자 (내역 보기에서 전달)
    let reservation: ReservationDTO

    var preview: CancellationPreviewDTO? = nil
    var isLoading: Bool = false
    /// 환불정보 로딩 실패 시 노출할 연결 오류 화면
    var connectionError: ConnectionErrorKind? = nil

    var selectedReason: ReservationCancelReason? = nil
    var isReasonDropdownOpen: Bool = false
    /// df: 체크 안됨
    var isAgreed: Bool = false

    var showConfirmAlert: Bool = false
    var isSubmitting: Bool = false
    /// 취소 실패 안내
    var message: String? = nil
    /// 취소 완료 → 직전 화면(내역 보기)으로 돌아감
    var isCompleted: Bool = false

    /// 3d: 2b, 3b 선택 완료 되어있을 경우만 버튼 활성화
    var canRequestCancel: Bool {
        selectedReason != nil && isAgreed && preview != nil && !isSubmitting
    }
}

// MARK: - Container
@MainActor
class ReservationCancelContainer: ObservableObject {
    @Published private(set) var state: ReservationCancelState

    init(reservation: ReservationDTO) {
        state = ReservationCancelState(reservation: reservation)
    }

    func handleIntent(_ intent: ReservationCancelIntent) {
        switch intent {
        case .load:
            load()
        case .toggleReasonDropdown:
            state.isReasonDropdownOpen.toggle()
        case .selectReason(let reason):
            state.selectedReason = reason
            state.isReasonDropdownOpen = false
        case .toggleAgreement:
            state.isAgreed.toggle()
        case .tapCancelRequest:
            guard state.canRequestCancel else { return }
            state.isReasonDropdownOpen = false
            state.showConfirmAlert = true
        case .dismissConfirmAlert:
            state.showConfirmAlert = false
        case .confirmCancel:
            cancel()
        case .dismissMessage:
            state.message = nil
        }
    }

    // MARK: - Private

    private func load() {
        // 화면 재진입(onAppear) 시 이미 받은 환불정보는 유지
        guard state.preview == nil, !state.isLoading else { return }
        state.isLoading = true
        state.connectionError = nil

        Task { @MainActor in
            do {
                state.preview = try await APIService.shared.getCancellationPreview(reservationId: state.reservation.reservationId)
            } catch {
                log("❌ [취소 요청] 예상 환불 조회 실패: \(error)")
                state.connectionError = error.connectionErrorKind
            }
            state.isLoading = false
        }
    }

    /// Alert_14 확인: 예약 취소 및 팝업창 종료되며 직전 화면 노출
    private func cancel() {
        state.showConfirmAlert = false
        guard !state.isSubmitting, let reason = state.selectedReason else { return }
        state.isSubmitting = true

        Task { @MainActor in
            do {
                let result = try await APIService.shared.cancelMyReservation(
                    reservationId: state.reservation.reservationId,
                    reason: reason.title
                )
                log("✅ [취소 요청] 예약 취소 완료: status=\(result.status ?? "-"), refunded=\(result.refundedAmount ?? 0)")
                state.isSubmitting = false
                state.isCompleted = true
            } catch APIError.serverError(_, _, let message) {
                // 이미 시작된 수련, 취소 불가 상태 등 서버 안내 문구 노출
                log("⚠️ [취소 요청] 예약 취소 불가: \(message)")
                state.isSubmitting = false
                state.message = message
            } catch {
                log("❌ [취소 요청] 예약 취소 실패: \(error)")
                state.isSubmitting = false
                state.message = "결제 취소에 실패했습니다.\n잠시 후 다시 시도해 주세요."
            }
        }
    }

    private func log(_ message: String) {
        #if DEBUG
        print(message)
        #endif
    }
}
