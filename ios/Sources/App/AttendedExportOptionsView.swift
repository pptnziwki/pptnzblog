import SwiftUI

/// 다녀온 공연을 이미지로 저장하기 전에 범위(전체/연도별)와 형식(여러 장/한 장)을 고른다.
struct AttendedExportOptionsView: View {
    let items: [NewsItem]
    let onSave: ([AttendedExporter.Group], AttendedExporter.Format) -> Void

    private enum Scope: String, CaseIterable, Identifiable {
        case all = "전체"
        case byYear = "연도별"

        var id: String { rawValue }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var scope: Scope = .all
    @State private var format: AttendedExporter.Format = .pages
    @State private var selectedYears: Set<Int>

    init(items: [NewsItem], onSave: @escaping ([AttendedExporter.Group], AttendedExporter.Format) -> Void) {
        self.items = items
        self.onSave = onSave
        _selectedYears = State(initialValue: Set(items.map(\.year)))
    }

    private var years: [Int] {
        Set(items.map(\.year)).sorted(by: >)
    }

    private var groups: [AttendedExporter.Group] {
        switch scope {
        case .all: return AttendedExporter.allGroup(items)
        case .byYear: return AttendedExporter.yearGroups(items, years: selectedYears)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("범위") {
                    // 세그먼트 컨트롤은 헤더 토글의 하늘색 글자 설정(전역)을 물려받아서 목록형을 쓴다.
                    Picker("범위", selection: $scope) {
                        ForEach(Scope.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()

                }

                if scope == .byYear {
                    Section("연도 선택") {
                        ForEach(years, id: \.self) { year in
                            yearRow(year)
                        }
                    }
                }

                Section {
                    Picker("저장 형식", selection: $format) {
                        ForEach(AttendedExporter.Format.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text("저장 형식")
                } footer: {
                    Text(summary)
                }
            }
            .navigationTitle("이미지로 저장")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        onSave(groups, format)
                        dismiss()
                    }
                    .disabled(groups.isEmpty)
                }
            }
            .tint(Color.pptnzCoral)
        }
    }

    private var summary: String {
        guard !groups.isEmpty else { return "저장할 연도를 선택해 주세요." }
        let count = AttendedExporter.imageCount(groups, format: format)
        let note = scope == .byYear ? " 연도마다 따로 만들어요." : ""
        return "이미지 \(count)장이 사진 앱에 저장돼요.\(note)"
    }

    private func yearRow(_ year: Int) -> some View {
        let isSelected = selectedYears.contains(year)
        return Button {
            if isSelected {
                selectedYears.remove(year)
            } else {
                selectedYears.insert(year)
            }
        } label: {
            HStack {
                Text(String(year) + "년")
                    .foregroundStyle(Color.pptnzInk)
                Text("\(items.filter { $0.year == year }.count)개")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.pptnzCoral : Color.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
