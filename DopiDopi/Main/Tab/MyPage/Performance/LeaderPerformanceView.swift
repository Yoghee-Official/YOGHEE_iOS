//
//  LeaderPerformanceView.swift
//  YOGHEE
//
//  PM_MO_1 성과보기 (피그마 3:14554 / 3:14343) + PM_MO_1_receipt 영수증 (3:14423)
//  진입: 지도자 마이페이지 세부 항목 "성과관리" (TMP_MO_1 7a)
//

import SwiftUI

// MARK: - Container
@MainActor
final class LeaderPerformanceContainer: ObservableObject {
    struct State: Equatable {
        var isLoading = true
        var connectionError: ConnectionErrorKind?
        var performance: LeaderPerformanceDTO?
        /// 3a 접기/펼치기 (기본 접힘)
        var expandedTypes: Set<String> = []
        /// 3c 영수증
        var receipt: LeaderClassReceiptDTO?
        var isLoadingReceipt = false
        var errorMessage: String?
    }

    @Published private(set) var state = State()

    func load() {
        state.isLoading = true
        state.connectionError = nil
        Task { @MainActor in
            do {
                state.performance = try await APIService.shared.getLeaderPerformance()
                state.isLoading = false
            } catch {
                state.connectionError = error.connectionErrorKind
                state.isLoading = false
            }
        }
    }

    func toggle(type: String) {
        if state.expandedTypes.contains(type) {
            state.expandedTypes.remove(type)
        } else {
            state.expandedTypes.insert(type)
        }
    }

    func openReceipt(classId: String) {
        guard !state.isLoadingReceipt else { return }
        state.isLoadingReceipt = true
        Task { @MainActor in
            do {
                state.receipt = try await APIService.shared.getLeaderClassReceipt(classId: classId)
            } catch {
                state.errorMessage = "영수증을 불러오지 못했어요. 다시 시도해 주세요."
            }
            state.isLoadingReceipt = false
        }
    }

    func closeReceipt() { state.receipt = nil }
    func dismissError() { state.errorMessage = nil }
}

// MARK: - View
struct LeaderPerformanceView: View {
    @StateObject private var container = LeaderPerformanceContainer()

    private var state: LeaderPerformanceContainer.State { container.state }

    var body: some View {
        ZStack {
            Color.SandBeige.ignoresSafeArea()

            if state.isLoading {
                LoadingView()
            } else if let error = state.connectionError {
                ConnectionErrorView(kind: error)
            } else if let performance = state.performance {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        totalRevenueCard(performance)
                        Text("나의 수련")
                            .pretendardFont(.bold, size: 16)
                            .foregroundColor(.DarkBlack)
                            .padding(.top, 36)
                            .padding(.leading, 8)
                        VStack(spacing: 12) {
                            classSection(type: "O", title: "하루수련", classes: performance.classes ?? [])
                            classSection(type: "R", title: "정규수련", classes: performance.classes ?? [])
                        }
                        .padding(.top, 16)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 40)
                }
            }

            if state.isLoadingReceipt {
                Color.black.opacity(0.2).ignoresSafeArea()
                LoadingView()
            }

            if let receipt = state.receipt {
                LeaderReceiptPopupView(receipt: receipt) { container.closeReceipt() }
            }
        }
        .customNavigationBar(title: "성과 보기")
        .alert(
            state.errorMessage ?? "",
            isPresented: Binding(get: { state.errorMessage != nil }, set: { if !$0 { container.dismissError() } })
        ) {
            Button("확인", role: .cancel) {}
        }
        .task { container.load() }
        .debugViewName()
    }

    // MARK: - 2a 누적 매출 / 2b 하루수련·정규수련 매출
    private func totalRevenueCard(_ p: LeaderPerformanceDTO) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "dollarsign.circle")
                    .font(.system(size: 16))
                    .foregroundColor(.DarkBlack)
                Text("누적 매출 (\((p.totalCount ?? 0).decimalString)건)")
                    .pretendardFont(.bold, size: 14)
                    .foregroundColor(.DarkBlack)
            }

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Spacer()
                Text((p.totalAmount ?? 0).decimalString)
                    .pretendardFont(.bold, size: 16)
                    .foregroundColor(.MindOrange)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("원")
                    .pretendardFont(.bold, size: 16)
                    .foregroundColor(.DarkBlack)
            }
            .padding(.top, 12)

            Rectangle()
                .fill(Color.DarkBlack.opacity(0.6))
                .frame(height: 1)
                .padding(.top, 20)

            VStack(spacing: 10) {
                revenueRow(title: "하루수련", revenue: p.oneDay)
                revenueRow(title: "정규수련", revenue: p.regular)
            }
            .padding(.top, 16)
        }
        .padding(16)
        .background(Color.FlowBlue)
        .cornerRadius(8)
    }

    private func revenueRow(title: String, revenue: RevenueDTO?) -> some View {
        HStack(spacing: 0) {
            Text(title)
                .pretendardFont(.regular, size: 10)
                .foregroundColor(.DarkBlack)
            Spacer()
            Text("\((revenue?.count ?? 0).decimalString) 건")
                .pretendardFont(.regular, size: 12)
                .foregroundColor(.DarkBlack)
                .frame(minWidth: 60, alignment: .trailing)
            Text("\((revenue?.amount ?? 0).decimalString) 원")
                .pretendardFont(.medium, size: 12)
                .foregroundColor(.DarkBlack)
                .frame(minWidth: 120, alignment: .trailing)
        }
    }

    // MARK: - 3a 나의 수련 (접기/펼치기) + 3b 수업 유닛 + 3c 성과 보기
    private func classSection(type: String, title: String, classes: [ClassPerformanceDTO]) -> some View {
        let items = classes.filter { ($0.type ?? "O") == type }
        let isExpanded = state.expandedTypes.contains(type)

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { container.toggle(type: type) }
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "doc.text")
                            .font(.system(size: 16))
                            .foregroundColor(.DarkBlack)
                        Text(title)
                            .pretendardFont(.bold, size: 14)
                            .foregroundColor(.DarkBlack)
                        Spacer()
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.DarkBlack)
                    }
                    Text("\(title)의 성과를 확인할 수 있어요.")
                        .pretendardFont(.regular, size: 10)
                        .foregroundColor(.Info)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                Rectangle()
                    .fill(Color.Background)
                    .frame(height: 1)
                    .padding(.top, 16)

                if items.isEmpty {
                    Text("개설한 \(title)이 없어요.")
                        .pretendardFont(.regular, size: 12)
                        .foregroundColor(.Info)
                        .padding(.top, 16)
                } else {
                    VStack(spacing: 16) {
                        ForEach(items) { item in
                            classUnit(item)
                        }
                    }
                    .padding(.top, 16)
                }
            }
        }
        .padding(20)
        .background(Color.CleanWhite)
        .cornerRadius(8)
    }

    private func classUnit(_ item: ClassPerformanceDTO) -> some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: item.thumbnail ?? "")) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    Color.Background
                }
            }
            .frame(width: 64, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                // 하루수련: 수련명·지도자명 / 정규수련: 수련원명·장소
                Text((item.isRegular ? item.centerName : item.className) ?? "")
                    .pretendardFont(.bold, size: 14)
                    .foregroundColor(.DarkBlack)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text((item.isRegular ? item.address : item.leaderName.map { "\($0) 지도자" }) ?? "")
                    .pretendardFont(.regular, size: 12)
                    .foregroundColor(.DarkBlack)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button {
                container.openReceipt(classId: item.classId)
            } label: {
                Text("성과 보기")
                    .pretendardFont(.medium, size: 12)
                    .foregroundColor(.CleanWhite)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(Color.MindOrange)
                    .cornerRadius(6)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - PM_MO_1_receipt 영수증 팝업 (a 월 매출 / b 결제 방법 / c 예약 인원 / d 닫기)
private struct LeaderReceiptPopupView: View {
    let receipt: LeaderClassReceiptDTO
    let onClose: () -> Void

    private var typeTitle: String { receipt.type == "R" ? "정규수련" : "하루수련" }

    var body: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            VStack(alignment: .leading, spacing: 0) {
                Text("영수증")
                    .pretendardFont(.bold, size: 14)
                    .foregroundColor(.DarkBlack)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 24)

                // a 월 매출
                sectionTitle("\(receipt.month ?? Calendar.current.component(.month, from: Date()))월 매출")
                    .padding(.top, 28)
                row(title: typeTitle, count: "\((receipt.count ?? 0).decimalString) 건", amount: "\((receipt.amount ?? 0).decimalString) 원")
                    .padding(.top, 20)

                divider.padding(.top, 20)

                // b 결제 방법
                sectionTitle("결제 방법").padding(.top, 20)
                VStack(spacing: 12) {
                    let methods = receipt.paymentMethods ?? []
                    if methods.isEmpty {
                        row(title: "-", count: "0 건", amount: "0 원")
                    } else {
                        ForEach(Array(methods.enumerated()), id: \.offset) { _, method in
                            row(
                                title: method.label ?? "미확인",
                                count: "\((method.count ?? 0).decimalString) 건",
                                amount: "\((method.amount ?? 0).decimalString) 원"
                            )
                        }
                    }
                }
                .padding(.top, 20)

                // c 예약 인원
                sectionTitle("예약 인원").padding(.top, 28)
                VStack(spacing: 12) {
                    row(title: "예약한 인원", count: nil, amount: "\((receipt.reservedCount ?? 0).decimalString) 명")
                    row(title: "취소한 인원", count: nil, amount: "\((receipt.cancelledCount ?? 0).decimalString) 명")
                }
                .padding(.top, 20)

                divider.padding(.top, 20)

                // d 닫기
                Button(action: onClose) {
                    Text("닫기")
                        .pretendardFont(.bold, size: 14)
                        .foregroundColor(.DarkBlack)
                        .frame(width: 106, height: 36)
                        .overlay(Capsule().stroke(Color.DarkBlack, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 12)
            .background(Color.CleanWhite)
            .padding(.horizontal, 16)
        }
    }

    private var divider: some View {
        Rectangle().fill(Color.DarkBlack).frame(height: 1)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .pretendardFont(.bold, size: 14)
            .foregroundColor(.DarkBlack)
    }

    private func row(title: String, count: String?, amount: String) -> some View {
        HStack(spacing: 0) {
            Text(title)
                .pretendardFont(.regular, size: 10)
                .foregroundColor(.Info)
            Spacer()
            if let count {
                Text(count)
                    .pretendardFont(.bold, size: 12)
                    .foregroundColor(.DarkBlack)
                    .frame(minWidth: 60, alignment: .trailing)
            }
            Text(amount)
                .pretendardFont(.bold, size: 12)
                .foregroundColor(.DarkBlack)
                .frame(minWidth: 120, alignment: .trailing)
        }
        .padding(.horizontal, 12)
    }
}
