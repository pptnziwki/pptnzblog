import SwiftUI

/// 일정을 직접 추가하거나, 직접 추가한 일정을 고치는 화면. 태그·날짜·이름·관련 URL.
struct ManualNewsEditorView: View {
    /// 수정할 일정. nil이면 새로 추가한다.
    let original: NewsItem?
    let onSave: (NewsItem) -> Void

    private enum Tag: String, CaseIterable, Identifiable {
        case live, release, tv, radio, work, etc

        var id: String { rawValue }
        var label: String { self == .etc ? "기타" : rawValue.uppercased() }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var tag: Tag
    @State private var date: Date
    @State private var name: String
    @State private var link: String

    init(original: NewsItem? = nil, onSave: @escaping (NewsItem) -> Void) {
        self.original = original
        self.onSave = onSave
        _tag = State(initialValue: original.flatMap { Tag(rawValue: $0.tag) } ?? .live)
        _date = State(initialValue: original.flatMap { Self.parseDate($0) } ?? Date())
        _name = State(initialValue: original?.content ?? "")
        _link = State(initialValue: original?.link ?? "")
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedLink: String { link.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// 비워두면 nil. "naver.me/abc"처럼 앞을 생략하면 https를 붙인다.
    private var normalizedLink: String? {
        guard !trimmedLink.isEmpty else { return nil }
        let candidate = trimmedLink.contains("://") ? trimmedLink : "https://" + trimmedLink
        guard !candidate.contains(" "),
              let url = URL(string: candidate),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              url.host()?.contains(".") == true else { return nil }
        return candidate
    }

    private var isLinkInvalid: Bool { !trimmedLink.isEmpty && normalizedLink == nil }
    private var canSave: Bool { !trimmedName.isEmpty && !isLinkInvalid }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("태그", selection: $tag) {
                        ForEach(Tag.allCases) { Text($0.label).tag($0) }
                    }
                    DatePicker("날짜", selection: $date, displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "ko_KR"))
                }

                Section("일정 이름") {
                    // 예시 문구가 한 줄에 다 보이도록 placeholder만 작게 쓴다.
                    TextField(
                        "일정 이름",
                        text: $name,
                        prompt: Text("ex. 2026 PEPPERTONES CONCERT 'OVERDRIVE'").font(.footnote),
                        axis: .vertical
                    )
                        .lineLimit(1...4)
                }

                Section {
                    TextField("https://", text: $link)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("관련 URL (선택)")
                } footer: {
                    if isLinkInvalid {
                        Text("주소 형식을 확인해 주세요.")
                            .foregroundStyle(Color.pptnzCoral)
                    } else {
                        Text("직접 추가한 일정은 이 기기에만 저장돼요.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.pptnzBackground)
            .navigationTitle(original == nil ? "일정 추가" : "일정 수정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        onSave(makeItem())
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
            .tint(Color.pptnzCoral)
        }
    }

    /// 날짜 표기는 사이트 원문과 같은 "2026/11/1" 형식.
    private func makeItem() -> NewsItem {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        let year = parts.year ?? 0
        return NewsItem(
            id: original?.id ?? NewsItem.manualIDPrefix + UUID().uuidString,
            tag: tag.rawValue,
            date: "\(year)/\(parts.month ?? 1)/\(parts.day ?? 1)",
            year: year,
            content: trimmedName,
            link: normalizedLink
        )
    }

    private static func parseDate(_ item: NewsItem) -> Date? {
        let key = item.sortKey
        return Calendar(identifier: .gregorian).date(
            from: DateComponents(year: key / 10000, month: key / 100 % 100, day: key % 100)
        )
    }
}

#Preview {
    ManualNewsEditorView { _ in }
}
