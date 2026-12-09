//
//  ReservationCancelView.swift
//  YOGHEE
//
//  취소 요청 (CL_MO_1, Figma 499-15664 / 취소 사유 드롭다운 1090-34562 / Alert_14 3-22693)
//  - 1a 뒤로가기 / 3c 이전: 직전 화면(내역 보기)으로 랜딩
//  - 2b 취소 사유 선택: 드롭다운 노출 (쿠폰/할인 혜택 변경, 예약 옵션 변경, 예약 의사 없어짐)
//  - 3a 환불정보: 결제 일자(paidAt) / 결제 취소 금액(paidAmount) / 결제 할인 취소 금액(nonRefundableAmount)
//  - 3b 주문 취소, 결제 서비스 이용 동의 체크박스 (df: 체크 안됨)
//  - 3d 취소 요청: 2b, 3b 선택 완료 시 활성화 → Alert_14 확인 시 예약 취소 후 직전 화면 노출
//

import SwiftUI

struct ReservationCancelView: View {
    @StateObject private var container: ReservationCancelContainer
    @Environment(\.dismiss) private var dismiss

    init(reservation: ReservationDTO) {
        _container = StateObject(wrappedValue: ReservationCancelContainer(reservation: reservation))
    }

    var body: some View {
        VStack(spacing: 0) {
            content
        }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(
                Color.SandBeige
                    .ignoresSafeArea()
                    .onTapGesture { closeDropdownIfNeeded() }
            )
            .customNavigationBar(title: "취소 요청")
            .onAppear {
                container.handleIntent(.load)
            }
            .onChange(of: container.state.isCompleted) { _, isCompleted in
                if isCompleted { dismiss() }
            }
            .overlay {
                if container.state.isSubmitting {
                    LoadingView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black.opacity(0.001))
                }
            }
            .overlay { alerts }
    }

    @ViewBuilder
    private var content: some View {
        if container.state.isLoading {
            Spacer()
            LoadingView()
            Spacer()
        } else if let connectionError = container.state.connectionError {
            ConnectionErrorView(kind: connectionError)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    // 2a / 2b: 수련 유닛 + 취소 사유 선택 (드롭다운이 아래 영역 위로 펼쳐지도록 zIndex)
                    classCard
                        .padding(.horizontal, 16.ratio())
                        .padding(.top, 22.ratio())
                        .zIndex(1)

                    // 3a ~ 3d: 환불정보
                    sectionTitle("환불정보")
                        .padding(.top, 24.ratio())
                    refundCard
                        .padding(.horizontal, 16.ratio())
                        .padding(.top, 20.ratio())

                    // 4a: 결제 취소 완료 후 환불 안내
                    sectionTitle("결제 취소 완료 후 환불 안내")
                        .padding(.top, 25.ratio())
                    RefundGuideView()
                        .padding(.horizontal, 16.ratio())
                        .padding(.top, 20.ratio())
                }
                .padding(.bottom, 40.ratio())
                .contentShape(Rectangle())
                .onTapGesture { closeDropdownIfNeeded() }
            }
        }
    }

    // MARK: - 2a / 2b: 수련 유닛 + 취소 사유 선택

    private var classCard: some View {
        VStack(spacing: 12.ratio()) {
            ReservationClassInfo(reservation: container.state.reservation)

            CancelReasonDropdown(
                selectedReason: container.state.selectedReason,
                isOpen: container.state.isReasonDropdownOpen,
                onToggle: { container.handleIntent(.toggleReasonDropdown) },
                onSelect: { container.handleIntent(.selectReason($0)) }
            )
            .zIndex(1)
        }
        .padding(.vertical, 20.ratio())
        .padding(.horizontal, CGFloat(12.5).ratio())
        .frame(maxWidth: .infinity)
        .cancelCardStyle()
    }

    // MARK: - 3a ~ 3d: 환불정보

    private var refundCard: some View {
        let preview = container.state.preview
        let paidDate = ReservationDateParser.date(from: container.state.reservation.paidAt)

        return VStack(alignment: .leading, spacing: 16.ratio()) {
            VStack(alignment: .leading, spacing: 12.ratio()) {
                // 결제 일자
                Text(ReservationDateParser.dashedDayText(paidDate))
                    .pretendardFont(.medium, size: 10)
                    .foregroundColor(.Info)
                    .tracking(-0.408)

                // 결제 취소 금액 (원 단위, 전체 노출)
                amountRow(title: "결제 취소 금액", amount: preview?.paidAmount, isDeduction: false)
                // 결제 할인 취소 금액 (원 단위, 전체 노출)
                amountRow(title: "결제 할인 취소 금액", amount: preview?.nonRefundableAmount, isDeduction: true)

                Rectangle()
                    .fill(Color.Background)
                    .frame(height: 1)

                agreementRow
            }

            // 3c 이전 / 3d 취소 요청
            HStack(spacing: 12.ratio()) {
                Button {
                    dismiss()
                } label: {
                    cancelButtonLabel(title: "이전", style: .previous)
                }
                .buttonStyle(.plain)

                Button {
                    container.handleIntent(.tapCancelRequest)
                } label: {
                    cancelButtonLabel(
                        title: "취소 요청",
                        style: container.state.canRequestCancel ? .active : .disabled
                    )
                }
                // 비활성 상태는 디자인상 흰 버튼이라 .disabled(흐리게 처리) 대신 Container에서 탭을 무시
                .buttonStyle(.plain)
            }
        }
        .padding(16.ratio())
        .frame(maxWidth: .infinity, alignment: .leading)
        .cancelCardStyle()
    }

    private func amountRow(title: String, amount: Int?, isDeduction: Bool) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .pretendardFont(.medium, size: 12)
            Spacer(minLength: 0)
            Text(Self.amountText(amount, isDeduction: isDeduction))
                .pretendardFont(.bold, size: 14)
        }
        .foregroundColor(.DarkBlack)
        .tracking(-0.408)
    }

    /// 3b: 주문 취소, 결제 서비스 이용 동의
    private var agreementRow: some View {
        Button {
            container.handleIntent(.toggleAgreement)
        } label: {
            HStack(spacing: 8) {
                AgreementCheckBox(isChecked: container.state.isAgreed)
                Text("주문 취소, 결제 서비스 이용 동의")
                    .pretendardFont(.regular, size: 10)
                    .foregroundColor(container.state.isAgreed ? .MindOrange : .Info)
                    .tracking(-0.408)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private enum CancelButtonStyle {
        /// 3c 이전
        case previous
        /// 3d 취소 요청 (사유 선택 + 동의 완료)
        case active
        /// 3d 취소 요청 비활성 (흰 배경 + 테두리)
        case disabled
    }

    private func cancelButtonLabel(title: String, style: CancelButtonStyle) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8)
        return Text(title)
            .pretendardFont(.medium, size: 12)
            .foregroundColor(style == .active ? .white : .DarkBlack)
            .tracking(-0.408)
            .frame(maxWidth: .infinity)
            .frame(height: 30.ratio())
            .background {
                switch style {
                case .previous: shape.fill(Color.Background)
                case .active: shape.fill(Color.MindOrange)
                case .disabled: shape.fill(Color.CleanWhite)
                }
            }
            .overlay {
                if style == .disabled {
                    shape.stroke(Color.Background, lineWidth: 1)
                }
            }
    }

    // MARK: - Common

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .pretendardFont(.bold, size: 16)
            .tracking(-0.408)
            .foregroundColor(.DarkBlack)
            .padding(.horizontal, 24.ratio())
    }

    private func closeDropdownIfNeeded() {
        if container.state.isReasonDropdownOpen {
            container.handleIntent(.toggleReasonDropdown)
        }
    }

    private static let amountFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter
    }()

    /// "30,000원" / 차감 금액은 "- 3,000원" (0원이면 부호 없이 "0원")
    private static func amountText(_ amount: Int?, isDeduction: Bool) -> String {
        guard let amount else { return "-" }
        let number = amountFormatter.string(from: NSNumber(value: amount)) ?? "\(amount)"
        return isDeduction && amount > 0 ? "- \(number)원" : "\(number)원"
    }

    // MARK: - Alerts

    @ViewBuilder
    private var alerts: some View {
        if container.state.showConfirmAlert {
            // Alert_14: 닫기 → 얼럿만 닫힘 / 확인 → 예약 취소 후 직전 화면 노출
            MessageBoxAlertView(
                message: "결제 취소 하시겠습니까?",
                confirmTitle: "확인",
                cancelTitle: "닫기",
                onConfirm: { container.handleIntent(.confirmCancel) },
                onDismiss: { container.handleIntent(.dismissConfirmAlert) }
            )
        } else if let message = container.state.message {
            MessageBoxAlertView(
                message: message,
                onConfirm: { container.handleIntent(.dismissMessage) },
                onDismiss: { container.handleIntent(.dismissMessage) }
            )
        }
    }
}

// MARK: - 2b: 취소 사유 선택 드롭다운 (SystemButtonDrop)
private struct CancelReasonDropdown: View {
    let selectedReason: ReservationCancelReason?
    let isOpen: Bool
    let onToggle: () -> Void
    let onSelect: (ReservationCancelReason) -> Void

    private static let headerHeight: CGFloat = 30

    var body: some View {
        header
            .overlay(alignment: .top) {
                // 펼친 목록은 아래 영역을 밀지 않고 위에 겹쳐 노출
                if isOpen {
                    expandedList
                }
            }
    }

    private var header: some View {
        Button(action: onToggle) {
            HStack(spacing: 8) {
                Text(selectedReason?.title ?? "취소 사유 선택")
                    .pretendardFont(.medium, size: 12)
                    .foregroundColor(.DarkBlack)
                    .tracking(-0.408)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image("DropdownArrowIcon")
                    .resizable()
                    .frame(width: 12, height: 6)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
            }
            .padding(.horizontal, 16)
            .frame(height: Self.headerHeight.ratio())
            .background(Color.CleanWhite)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.Background, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var expandedList: some View {
        VStack(spacing: 0) {
            header
            VStack(spacing: 4) {
                ForEach(ReservationCancelReason.allCases, id: \.self) { reason in
                    Button {
                        onSelect(reason)
                    } label: {
                        Text(reason.title)
                            .pretendardFont(.medium, size: 12)
                            .foregroundColor(.DarkBlack)
                            .tracking(-0.408)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 4)
                            .background(selectedReason == reason ? Color.Background : Color.clear)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 8)
        }
        .background(Color.CleanWhite)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.Background, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.07), radius: 5)
    }
}

// MARK: - 3b: 동의 체크박스 (16 x 16, 흰 배경 / 체크 안됨: Info 테두리, 체크: MindOrange 테두리 + 원)
private struct AgreementCheckBox: View {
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

// MARK: - 4a: 결제 취소 완료 후 환불 안내
private struct RefundGuideView: View {
    private struct Item {
        let title: String
        let details: [String]
    }

    private static let items: [Item] = [
        Item(title: "신용/체크카드 (카드간편결제 포함)",
             details: ["결제 카드 승인 내역 취소로 진행되며 요기 취소완료 후 환불까지 최대 3~5 영업일 소요"]),
        Item(title: "무통장 입금",
             details: ["요기에 등록된 환불계좌로 입금되며 최대 2~3영업일 소요"]),
        Item(title: "휴대폰 결제",
             details: [
                "결제와 취소완료가 같은 달에 진행됐을 경우 휴대폰 이용금액에 합산되지 않음 (휴대폰 이용 금액으로 청구되지 않음)",
                "결제와 취소완료가 다른 달에 진행됐을 경우 휴대폰 이용금액에 합산하여 청구되며 요기에 등록된 환불계좌로 입금되며 최대 2~3영업일 소요"
             ]),
        Item(title: "카카오페이머니",
             details: ["요기 취소완료 즉시 카카오페이머니로 환급"]),
        Item(title: "네이버페이 계좌간편결제(계좌이체)",
             details: ["네이버페이에 등록된 환불계좌로 입금되며 최대 2 영업일 소요"]),
        Item(title: "네이버페이머니",
             details: ["요기 취소완료 즉시 결제한 사용자 네이버ID의 네이버페이머니로 재적립"]),
        Item(title: "퀵계좌이체",
             details: ["요기 취소완료 시 고객님이 결제하신 계좌로 환불되며 최대 1~2영업일 소요"]),
        Item(title: "토스페이 계좌간편결제(계좌이체)",
             details: ["토스페이에 등록된 환불계좌로 입금되며 최대 2영업일 소요"])
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Self.items, id: \.title) { item in
                bulletRow(item.title, color: .DarkBlack, indent: 4)
                ForEach(item.details, id: \.self) { detail in
                    bulletRow(detail, color: .Info, indent: 19)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func bulletRow(_ text: String, color: Color, indent: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("•")
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .pretendardFont(.medium, size: 10)
        .foregroundColor(color)
        .tracking(-0.408)
        .padding(.leading, indent)
    }
}

private extension View {
    /// 흰 배경 + Background 테두리 카드 (radius 8)
    /// 카드 밖으로 펼쳐지는 취소 사유 드롭다운이 잘리거나 테두리에 가려지지 않도록
    /// clipShape·overlay 없이 배경에만 둥근 바탕과 테두리를 그린다
    func cancelCardStyle() -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.CleanWhite)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.Background, lineWidth: 1)
                    )
            )
    }
}
