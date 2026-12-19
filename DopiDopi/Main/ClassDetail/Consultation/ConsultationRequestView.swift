//
//  ConsultationRequestView.swift
//  YOGHEE
//
//  CD_MO_2_popup 상담 예약 전화번호 등록 (피그마 552:20135)
//  1a 수련원 정보 / 1b 안내 문구 / 1c 전화번호 / 1d 개인정보 전달 동의 / 1e 등록 / 1f 닫기
//

import SwiftUI

struct ConsultationRequestView: View {
    let center: CenterInfo?
    @ObservedObject var container: ConsultationRequestContainer

    @FocusState private var isPhoneFocused: Bool
    /// 1c 한 번이라도 입력을 시도했는지 (방어문구 노출 시점)
    @State private var didEditPhone = false
    /// 1d 보기 → TU_MO_2 개인정보 처리방침
    @State private var showPrivacyPolicy = false

    private var state: ConsultationRequestState { container.state }

    var body: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture { isPhoneFocused = false }

            VStack(spacing: 0) {
                centerInfo
                Divider().overlay(Color.Background)
                form
                Spacer(minLength: 0)
                buttons
            }
            .frame(maxWidth: .infinity)
            .frame(height: 638)
            .background(Color.CleanWhite)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .padding(.horizontal, 16)
        }
        .sheet(isPresented: $showPrivacyPolicy) {
            NavigationStack {
                PolicyWebView(policy: .privacy)
            }
        }
        .debugViewName()
    }

    // MARK: - 1a 수련원 정보
    private var centerInfo: some View {
        HStack(alignment: .top, spacing: 12) {
            AsyncImage(url: URL(string: center?.thumbnail ?? "")) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    Color.Background
                }
            }
            .frame(width: 64, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text(center?.name ?? "")
                    .pretendardFont(.bold, size: 14)
                    .foregroundColor(.DarkBlack)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(center?.fullAddress ?? center?.roadAddress ?? "")
                    .pretendardFont(.regular, size: 12)
                    .foregroundColor(.DarkBlack)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 30)
    }

    // MARK: - 1b ~ 1d
    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 1b 안내 문구
            Text("상담 연락 받으실 전화번호를 입력해주세요.\n해당 요가원에서 연락을 드릴 예정입니다.")
                .pretendardFont(.bold, size: 14)
                .foregroundColor(.DarkBlack)
                .fixedSize(horizontal: false, vertical: true)

            // 1c 전화번호 (숫자 키보드, 하이픈 자동)
            TextField(
                "",
                text: Binding(
                    get: { state.phone },
                    set: {
                        didEditPhone = true
                        container.handleIntent(.setPhone($0))
                    }
                ),
                prompt: Text("010-0000-0000").foregroundColor(.Info)
            )
            .pretendardFont(.regular, size: 14)
            .foregroundColor(.DarkBlack)
            .keyboardType(.numberPad)
            .textContentType(.telephoneNumber)
            .focused($isPhoneFocused)
            .padding(.top, 39)
            .padding(.bottom, 8)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Color.DarkBlack).frame(height: 0.5)
            }

            // 1c 방어문구: 입력하지 않았거나 형식이 맞지 않을 때
            Text("*전화번호를 입력하세요.")
                .pretendardFont(.regular, size: 14)
                .foregroundColor(.MindOrange)
                .padding(.top, 6)
                .opacity(didEditPhone && !state.isPhoneValid ? 1 : 0)

            // 1d 제3자 개인정보 전달 동의 + 보기(TU_MO_2)
            HStack(spacing: 8) {
                Button {
                    container.handleIntent(.toggleAgreement)
                } label: {
                    HStack(spacing: 8) {
                        ConsultationCheckBox(isChecked: state.isAgreed)
                        Text("제3자 개인정보 전달 동의")
                            .pretendardFont(.regular, size: 14)
                            .foregroundColor(.DarkBlack)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    showPrivacyPolicy = true
                } label: {
                    Text("(보기)")
                        .pretendardFont(.regular, size: 14)
                        .foregroundColor(.DarkBlack)
                        .underline()
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 16)
        }
        .padding(.horizontal, 20)
        .padding(.top, 46)
    }

    // MARK: - 1f 닫기 / 1e 등록
    private var buttons: some View {
        HStack {
            Button {
                container.handleIntent(.dismiss)
            } label: {
                Text("닫기")
                    .pretendardFont(.bold, size: 14)
                    .foregroundColor(.DarkBlack)
                    .frame(width: 90, height: 40)
                    .background(Color.Background)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                isPhoneFocused = false
                container.handleIntent(.submitPhone)
            } label: {
                ZStack {
                    if state.isSubmitting {
                        ProgressView().tint(.CleanWhite)
                    } else {
                        Text("등록")
                            .pretendardFont(.bold, size: 14)
                            .foregroundColor(.CleanWhite)
                    }
                }
                .frame(width: 90, height: 40)
                .background(state.canSubmit ? Color.MindOrange : Color.Info)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!state.canSubmit)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 26)
    }
}

// MARK: - 1d 체크박스 (CL_MO_1 동의 체크박스와 같은 모양)
private struct ConsultationCheckBox: View {
    let isChecked: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(Color.CleanWhite)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(isChecked ? Color.MindOrange : Color.Info, lineWidth: 0.5)
            )
            .overlay {
                if isChecked {
                    Circle()
                        .fill(Color.MindOrange)
                        .frame(width: 10, height: 10)
                }
            }
            .frame(width: 16, height: 16)
    }
}
