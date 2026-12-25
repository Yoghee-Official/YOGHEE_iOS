//
//  OnedayReservationSheetView.swift
//  YOGHEE
//
//  하루수련 예약 바텀시트. 같은 시트 안에서 option1(선택) ↔ option2(미리보기)를 전환
//

import SwiftUI

struct OnedayReservationSheetView: View {
    @ObservedObject var container: OnedayReservationContainer
    /// option2 2b 계속 → 결제(CO_MO_1)
    let onContinue: (OnedayReservationSelection) -> Void

    private var state: OnedayReservationState { container.state }

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Color.Info)
                .frame(width: 80, height: 4)
                .padding(.top, 16)

            // 작은 기기에서는 내용만 스크롤되고 하단 버튼은 고정
            ScrollView(.vertical, showsIndicators: false) {
                switch state.step {
                case .option:
                    OnedayReservationOptionView(container: container)
                case .preview:
                    OnedayReservationPreviewView(state: state)
                }
            }
            .scrollBounceBehavior(.basedOnSize)

            Rectangle()
                .fill(Color.Background)
                .frame(height: 1)
                .padding(.horizontal, 28)

            buttons
        }
        .presentationDetents([.height(619)])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(16)
        .presentationBackground(Color.SandBeige)
        .debugViewName()
    }

    // MARK: - 2a 닫기·이전 / 2b 계속
    private var buttons: some View {
        HStack {
            switch state.step {
            case .option:
                capsuleButton("닫기", color: .Background) {
                    container.handleIntent(.dismiss)
                }
                Spacer()
                capsuleButton("계속", color: .NatureGreen, isEnabled: state.selection != nil) {
                    container.handleIntent(.showPreview)
                }
            case .preview:
                capsuleButton("이전", color: .Background) {
                    container.handleIntent(.backToOption)
                }
                Spacer()
                capsuleButton("계속", color: .NatureGreen, isEnabled: state.selection != nil) {
                    if let selection = state.selection { onContinue(selection) }
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 24)
        .padding(.bottom, 12)
    }

    private func capsuleButton(
        _ title: String,
        color: Color,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .pretendardFont(.semiBold, size: 15)
                .foregroundColor(isEnabled ? .DarkBlack : .CleanWhite)
                .frame(width: 90, height: 42)
                .background(isEnabled ? color : Color.Info)
                .clipShape(Capsule())
        }
        .buttonStyle(ReservationButtonStyle())
        .disabled(!isEnabled)
    }
}

/// 비활성 색을 직접 지정하는 버튼용 (.plain은 비활성 시 한 번 더 흐려져 디자인 색과 달라짐)
struct ReservationButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
