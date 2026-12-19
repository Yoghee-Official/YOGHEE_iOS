//
//  OpenedClassEditEntryView.swift
//  YOGHEE
//
//  개설한 수련 목록(OC_MO_1) 3c 더보기 → 수정 / 복사
//  GET /api/leader/classes/{classId}로 받은 값을 수련 등록 단계에 채운 뒤, 수련 유형 선택을 건너뛰고 1단계(수련 설명)부터 시작
//  - 수정: 마지막 단계 저장이 PUT /api/class/{classId}
//  - 복사: 같은 값으로 새 수련 등록 (하루수련만, 지난 일정 제외)
//

import SwiftUI

struct OpenedClassEditEntryView: View {
    let classId: String
    let mode: ClassRegisterPrefillMode

    @StateObject private var container = ClassRegisterContainer()
    @State private var isReady = false
    @State private var errorKind: ConnectionErrorKind?

    var body: some View {
        Group {
            if isReady {
                OnedayClassExplanationRegisterView(container: container)
            } else if let errorKind {
                ConnectionErrorView(kind: errorKind)
                    .customNavigationBar(title: mode == .edit ? "수련 수정" : "수련 복사")
            } else {
                LoadingView()
                    .background(Color.SandBeige)
                    .customNavigationBar(title: mode == .edit ? "수련 수정" : "수련 복사")
            }
        }
        .task {
            guard !isReady, errorKind == nil else { return }
            do {
                let edit = try await APIService.shared.getLeaderClassForEdit(classId: classId)
                await container.prefill(from: edit, mode: mode)
                isReady = true
            } catch {
                errorKind = error.connectionErrorKind
            }
        }
    }
}
