//
//  ClassDetailContainer.swift
//  YOGHEE
//

import SwiftUI

// MARK: - Intent
enum ClassDetailIntent {
    case load(classId: String)
    /// 화면은 유지한 채 상세만 다시 조회 (로그인 후 예약 가능 여부 갱신)
    case refresh(classId: String)
}

// MARK: - State
struct ClassDetailState: Equatable {
    var isLoading: Bool = true
    /// 상세 로드 실패 시 노출할 연결 오류 화면 (404 CLASS_NOT_FOUND → 페이지 연결 오류)
    var connectionError: ConnectionErrorKind?
    var detail: YogaClassDetailDTO?

    static func == (lhs: ClassDetailState, rhs: ClassDetailState) -> Bool {
        lhs.isLoading == rhs.isLoading &&
        lhs.connectionError == rhs.connectionError &&
        lhs.detail?.classId == rhs.detail?.classId
    }
}

// MARK: - Container
@MainActor
class ClassDetailContainer: ObservableObject {
    @Published private(set) var state = ClassDetailState()

    func handleIntent(_ intent: ClassDetailIntent) {
        switch intent {
        case .load(let classId):
            load(classId: classId)
        case .refresh(let classId):
            refresh(classId: classId)
        }
    }

    private func refresh(classId: String) {
        Task {
            do {
                self.state.detail = try await APIService.shared.getClassDetail(classId: classId).data
            } catch {
                print("❌ 클래스 상세 갱신 실패: \(error)")
            }
        }
    }

    private func load(classId: String) {
        state.isLoading = true
        state.connectionError = nil

        Task {
            do {
                let response = try await APIService.shared.getClassDetail(classId: classId)
                self.state.detail = response.data
                self.state.isLoading = false
            } catch {
                print("❌ 클래스 상세 로딩 실패: \(error)")
                self.state.connectionError = error.connectionErrorKind
                self.state.isLoading = false
            }
        }
    }
}
