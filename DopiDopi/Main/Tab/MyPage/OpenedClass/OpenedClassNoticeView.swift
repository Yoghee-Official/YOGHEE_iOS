//
//  OpenedClassNoticeView.swift
//  YOGHEE
//
//  OC_MO_1_popup 개설한 수련 공지사항 전송 팝업 (피그마 3:13921 / 3:14039 / 3:14148)
//  a 수련 유닛 / b 제목 안내 / c 내용(최대 3000자) / d 전체 전송 / e 달력(당월, 날짜별 회차) / f 공지 전송 수업 유닛 / g 닫기 / h 전송 → Alert_6
//  회차: GET /api/leader/classes/{classId}/sessions?year&month
//  전송: POST /api/leader/notifications {classId, content, sessionIds?} (제목은 서버가 '[공지사항] 수업명 공지 안내'로 생성)
//

import SwiftUI

// MARK: - 회차 (LeaderSessionDto 중 공지 팝업에 필요한 값)
struct LeaderNoticeSessionDTO: Codable, Equatable, Identifiable {
    let sessionId: String
    let instructorName: String?
    let startsAt: String?
    let endsAt: String?
    let status: String?

    var id: String { sessionId }
    var startDate: Date? { ReservationDateParser.date(from: startsAt) }
    var endDate: Date? { ReservationDateParser.date(from: endsAt) }
    var isCancelled: Bool { status == "CANCELLED" }
}

// MARK: - Container
@MainActor
final class OpenedClassNoticeContainer: ObservableObject {
    struct State: Equatable {
        var content = ""
        /// d 전체 전송 (선택 시 달력 비활성화)
        var sendToAll = false
        var month: Date = Calendar.seoul.startOfMonth(for: Date())
        var sessions: [LeaderNoticeSessionDTO] = []
        var isLoadingSessions = false
        var selectedDay: Date?
        /// f 공지 전송 수업 유닛 (선택 순서 유지)
        var selectedSessions: [LeaderNoticeSessionDTO] = []
        var showConfirm = false
        var isSending = false
        var errorMessage: String?
        var didSend = false

        var canSend: Bool {
            !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (sendToAll || !selectedSessions.isEmpty)
            && !isSending
        }
    }

    static let maxLength = 3000

    @Published private(set) var state = State()
    let item: LeaderClassDTO

    init(item: LeaderClassDTO) {
        self.item = item
    }

    func loadSessions() {
        let calendar = Calendar.seoul
        let year = calendar.component(.year, from: state.month)
        let month = calendar.component(.month, from: state.month)
        state.isLoadingSessions = true
        Task { @MainActor in
            do {
                let sessions = try await APIService.shared.getLeaderClassSessions(classId: item.classId, year: year, month: month)
                state.sessions = sessions.filter { !$0.isCancelled }
            } catch {
                state.sessions = []
                print("❌ 공지 팝업 회차 조회 실패: \(error)")
            }
            state.isLoadingSessions = false
        }
    }

    func setContent(_ value: String) { state.content = String(value.prefix(Self.maxLength)) }

    func toggleSendToAll() {
        state.sendToAll.toggle()
        if state.sendToAll {
            state.selectedDay = nil
            state.selectedSessions = []
        }
    }

    func moveMonth(_ offset: Int) {
        guard !state.sendToAll,
              let next = Calendar.seoul.date(byAdding: .month, value: offset, to: state.month) else { return }
        state.month = next
        state.selectedDay = nil
        loadSessions()
    }

    func selectDay(_ day: Date) {
        guard !state.sendToAll else { return }
        state.selectedDay = Calendar.seoul.isDate(day, inSameDayAs: state.selectedDay ?? .distantPast) ? nil : day
    }

    func toggleSession(_ session: LeaderNoticeSessionDTO) {
        if let index = state.selectedSessions.firstIndex(where: { $0.id == session.id }) {
            state.selectedSessions.remove(at: index)
        } else {
            state.selectedSessions.append(session)
        }
    }

    func requestSend() {
        guard state.canSend else { return }
        state.showConfirm = true
    }

    func cancelConfirm() { state.showConfirm = false }

    func send() {
        state.showConfirm = false
        state.isSending = true
        let sessionIds = state.sendToAll ? [] : state.selectedSessions.map(\.sessionId)
        Task { @MainActor in
            do {
                try await APIService.shared.sendLeaderNotice(
                    classId: item.classId,
                    content: state.content.trimmingCharacters(in: .whitespacesAndNewlines),
                    sessionIds: sessionIds
                )
                state.isSending = false
                state.didSend = true
            } catch {
                state.isSending = false
                if case APIError.serverError(_, _, let message) = error, !message.isEmpty {
                    state.errorMessage = message
                } else {
                    state.errorMessage = "공지사항을 전송하지 못했어요. 다시 시도해 주세요."
                }
            }
        }
    }

    func dismissError() { state.errorMessage = nil }

    func sessions(on day: Date) -> [LeaderNoticeSessionDTO] {
        state.sessions.filter { session in
            guard let start = session.startDate else { return false }
            return Calendar.seoul.isDate(start, inSameDayAs: day)
        }
    }

    func hasSession(on day: Date) -> Bool { !sessions(on: day).isEmpty }
}

extension Calendar {
    /// 서버 일정은 한국 시간 기준
    static let seoul: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        calendar.locale = Locale(identifier: "ko_KR")
        calendar.firstWeekday = 2 // 월요일 시작
        return calendar
    }()

    func startOfMonth(for date: Date) -> Date {
        self.date(from: dateComponents([.year, .month], from: date)) ?? date
    }
}

// MARK: - View
struct OpenedClassNoticeView: View {
    @StateObject private var container: OpenedClassNoticeContainer
    @FocusState private var isEditorFocused: Bool

    let onClose: () -> Void
    let onSent: () -> Void

    init(item: LeaderClassDTO, onClose: @escaping () -> Void, onSent: @escaping () -> Void) {
        _container = StateObject(wrappedValue: OpenedClassNoticeContainer(item: item))
        self.onClose = onClose
        self.onSent = onSent
    }

    private var state: OpenedClassNoticeContainer.State { container.state }
    private var item: LeaderClassDTO { container.item }
    private let calendar = Calendar.seoul

    var body: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture { isEditorFocused = false }

            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        classUnit
                        titleSection
                        divider
                        contentSection
                        divider
                        sendToAllRow
                        calendarSection
                        if !state.selectedSessions.isEmpty {
                            divider
                            selectedSessionUnits
                        }
                    }
                }
                .scrollDismissesKeyboard(.interactively)

                buttons
            }
            .background(Color.CleanWhite)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .padding(.horizontal, 16)
            .padding(.vertical, 40)

            if state.showConfirm {
                // Alert_6: 닫기 → 팝업으로 복귀 / 확인 → 전송 후 팝업 종료
                MessageBoxAlertView(
                    message: "공지사항을 전송하시겠습니까?",
                    cancelTitle: "닫기",
                    confirmColor: .MindOrange,
                    onConfirm: { container.send() },
                    onDismiss: { container.cancelConfirm() }
                )
            }
        }
        .onAppear { container.loadSessions() }
        .onChange(of: state.didSend) { _, sent in
            if sent { onSent() }
        }
        .alert(
            state.errorMessage ?? "",
            isPresented: Binding(get: { state.errorMessage != nil }, set: { if !$0 { container.dismissError() } })
        ) {
            Button("확인", role: .cancel) {}
        }
        .debugViewName()
    }

    private var divider: some View {
        Rectangle().fill(Color.Background).frame(height: 1)
    }

    // MARK: - a 수련 유닛
    private var classUnit: some View {
        HStack(alignment: .top, spacing: 16) {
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
                Text(item.title)
                    .pretendardFont(.bold, size: 14)
                    .foregroundColor(.DarkBlack)
                    .lineLimit(1)
                if let subtitle = item.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .pretendardFont(.regular, size: 12)
                        .foregroundColor(.Info)
                        .lineLimit(1)
                }
                Text(item.isRegular ? "정규수련" : "하루수련")
                    .pretendardFont(.regular, size: 10)
                    .foregroundColor(.DarkBlack)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(item.isRegular ? Color.FlowBlue : Color.NatureGreen)
                    .cornerRadius(4)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 38)
    }

    // MARK: - b 제목 안내
    private var titleSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("제목")
                .pretendardFont(.regular, size: 12)
                .foregroundColor(.Info)
            Text("제목은 '[공지사항] \(item.title) 공지 안내' 으로 안내됩니다.")
                .pretendardFont(.medium, size: 12)
                .foregroundColor(.DarkBlack)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
        .padding(.top, 40)
        .padding(.bottom, 20)
    }

    // MARK: - c 내용 (최대 3000자)
    private var contentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("내용")
                .pretendardFont(.regular, size: 12)
                .foregroundColor(.Info)
            ZStack(alignment: .topLeading) {
                if state.content.isEmpty {
                    Text("공지사항 내용 입력 공간입니다.\n\n반복적인 글과 무분별한 홍보성 글은 추후 수련 개설 시 개설이 제한될 수 있습니다.")
                        .pretendardFont(.regular, size: 12)
                        .foregroundColor(.Info)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
                TextEditor(text: Binding(get: { state.content }, set: { container.setContent($0) }))
                    .pretendardFont(.regular, size: 12)
                    .foregroundColor(.DarkBlack)
                    .scrollContentBackground(.hidden)
                    .focused($isEditorFocused)
                    .frame(minHeight: 90)
            }
            Text("\(state.content.count) / \(OpenedClassNoticeContainer.maxLength)")
                .pretendardFont(.regular, size: 12)
                .foregroundColor(.Info)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 20)
    }

    // MARK: - d 전체 전송
    private var sendToAllRow: some View {
        Button {
            container.toggleSendToAll()
        } label: {
            HStack(spacing: 8) {
                Text("수련을 듣는 전체 요기니에게 전송하겠습니까?")
                    .pretendardFont(.regular, size: 10)
                    .foregroundColor(.MindOrange)
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.CleanWhite)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.MindOrange, lineWidth: 1))
                    .overlay {
                        if state.sendToAll {
                            Circle().fill(Color.MindOrange).frame(width: 10, height: 10)
                        }
                    }
                    .frame(width: 16, height: 16)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    // MARK: - e 달력
    private var calendarSection: some View {
        let disabled = state.sendToAll
        return VStack(spacing: 16) {
            HStack {
                Text(String(calendar.component(.year, from: state.month)))
                    .pretendardFont(.bold, size: 16)
                    .foregroundColor(.DarkBlack)
                Spacer()
                Button { container.moveMonth(-1) } label: {
                    Image(systemName: "arrowtriangle.left.fill").font(.system(size: 8)).foregroundColor(.DarkBlack).frame(width: 28, height: 28)
                }
                Text("\(calendar.component(.month, from: state.month))월")
                    .pretendardFont(.bold, size: 14)
                    .foregroundColor(.DarkBlack)
                    .frame(minWidth: 40)
                Button { container.moveMonth(1) } label: {
                    Image(systemName: "arrowtriangle.right.fill").font(.system(size: 8)).foregroundColor(.DarkBlack).frame(width: 28, height: 28)
                }
            }
            .buttonStyle(.plain)

            let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(["월", "화", "수", "목", "금", "토", "일"], id: \.self) { weekday in
                    Text(weekday)
                        .pretendardFont(.medium, size: 12)
                        .foregroundColor(.DarkBlack)
                }
                ForEach(Array(monthCells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        dayCell(day, disabled: disabled)
                    } else {
                        Color.clear.frame(height: 28)
                    }
                }
            }

            if let day = state.selectedDay, !disabled {
                daySessions(day)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
        .opacity(disabled ? 0.4 : 1)
        .allowsHitTesting(!disabled)
        .overlay {
            if state.isLoadingSessions {
                ProgressView()
            }
        }
    }

    /// 월요일 시작 달력 칸 (앞쪽 빈칸은 nil)
    private var monthCells: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: state.month) else { return [] }
        let weekday = calendar.component(.weekday, from: state.month) // 1=일
        let leading = (weekday + 5) % 7
        let days: [Date?] = range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: state.month) }
        return Array(repeating: nil, count: leading) + days
    }

    private func dayCell(_ day: Date, disabled: Bool) -> some View {
        let hasSession = container.hasSession(on: day)
        let isSelected = state.selectedDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        return Button {
            container.selectDay(day)
        } label: {
            Text("\(calendar.component(.day, from: day))")
                .pretendardFont(hasSession ? .bold : .regular, size: 12)
                .foregroundColor(disabled ? .Info : .DarkBlack)
                .frame(width: 28, height: 28)
                .background {
                    if hasSession && !disabled {
                        Circle().fill(isSelected ? Color.NatureGreen : Color.NatureGreen.opacity(0.5))
                    }
                }
        }
        .buttonStyle(.plain)
        .disabled(!hasSession)
    }

    /// 선택한 날짜의 시간표 (시작-종료 / 강사명), 선택된 회차는 주황
    private func daySessions(_ day: Date) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(container.sessions(on: day)) { session in
                    let isSelected = state.selectedSessions.contains { $0.id == session.id }
                    Button {
                        container.toggleSession(session)
                    } label: {
                        sessionChip(session, showDate: false, isSelected: isSelected)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - f 공지 전송 수업 유닛 (x로 제외)
    private var selectedSessionUnits: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(state.selectedSessions) { session in
                    sessionChip(session, showDate: true, isSelected: true)
                        .overlay(alignment: .topTrailing) {
                            Button {
                                container.toggleSession(session)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundColor(.DarkBlack)
                                    .frame(width: 18, height: 18)
                                    .background(Color.Background)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .offset(x: 6, y: -8)
                        }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
        }
    }

    private func sessionChip(_ session: LeaderNoticeSessionDTO, showDate: Bool, isSelected: Bool) -> some View {
        VStack(spacing: 4) {
            if showDate, let start = session.startDate {
                Text(Self.dateText(start))
                    .pretendardFont(.medium, size: 12)
                    .foregroundColor(.CleanWhite)
                Rectangle().fill(Color.CleanWhite.opacity(0.6)).frame(height: 0.5)
            }
            Text(Self.timeRange(session))
                .pretendardFont(.medium, size: 12)
                .foregroundColor(.CleanWhite)
            Rectangle().fill(Color.CleanWhite.opacity(0.6)).frame(height: 0.5)
            Text(session.instructorName ?? "-")
                .pretendardFont(.regular, size: 10)
                .foregroundColor(.CleanWhite)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(width: 72)
        .background(isSelected ? Color.MindOrange : Color.Info)
        .cornerRadius(4)
    }

    // MARK: - g 닫기 / h 전송
    private var buttons: some View {
        HStack {
            Button(action: onClose) {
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
                isEditorFocused = false
                container.requestSend()
            } label: {
                ZStack {
                    if state.isSending {
                        ProgressView().tint(.CleanWhite)
                    } else {
                        Text("전송")
                            .pretendardFont(.bold, size: 14)
                            .foregroundColor(.CleanWhite)
                    }
                }
                .frame(width: 90, height: 40)
                .background(state.canSend ? Color.MindOrange : Color.Info)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!state.canSend)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 20)
    }

    // MARK: - 포맷
    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.dateFormat = format
        return formatter
    }
    private static let dateFormatter = formatter("yyyy.MM.dd")
    private static let hourFormatter = formatter("H:mm")

    static func dateText(_ date: Date) -> String { dateFormatter.string(from: date) }

    static func timeRange(_ session: LeaderNoticeSessionDTO) -> String {
        let start = session.startDate.map { hourFormatter.string(from: $0) } ?? ""
        let end = session.endDate.map { hourFormatter.string(from: $0) } ?? ""
        return end.isEmpty ? start : "\(start)-\(end)"
    }
}
