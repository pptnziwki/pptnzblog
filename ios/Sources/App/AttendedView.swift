import SwiftUI

/// 다녀온 공연 모아보기. 연도별로 접고 펼 수 있고(기본은 모두 펼침), 좌측 상단 버튼으로 이미지 저장.
struct AttendedView: View {
    @ObservedObject private var attended = AttendedStore.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var isExporting = false
    @State private var exportMessage: String?
    @State private var showsExportOptions = false
    /// 저장 옵션 시트가 닫힌 뒤에 저장할 내용. (시트가 떠 있는 동안 권한 팝업/알림을 겹쳐 띄우지 않기 위함)
    @State private var pendingExport: (groups: [AttendedExporter.Group], format: AttendedExporter.Format)?
    @State private var collapsedYears: Set<Int> = []

    private var itemsByYear: [(year: Int, items: [NewsItem])] {
        let sorted = attended.sortedItems
        return Set(sorted.map(\.year)).sorted(by: >).map { year in
            (year: year, items: sorted.filter { $0.year == year })
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if attended.items.isEmpty {
                    ContentUnavailableView(
                        "다녀온 공연이 없어요",
                        systemImage: "ticket",
                        description: Text("NEWS 목록에서 공연 오른쪽 체크박스를 눌러 추가해보세요.")
                    )
                } else {
                    List {
                        ForEach(itemsByYear, id: \.year) { group in
                            Section {
                                if !collapsedYears.contains(group.year) {
                                    ForEach(group.items) { item in
                                        NewsRowView(item: item) {
                                            if let url = item.linkURL { openURL(url) }
                                        }
                                    }
                                }
                            } header: {
                                yearHeader(group.year, count: group.items.count)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                    .background(Color.pptnzBackground)
                }
            }
            .navigationTitle("다녀온 공연 \(attended.items.count > 0 ? "(\(attended.items.count))" : "")")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showsExportOptions = true
                    } label: {
                        if isExporting {
                            ProgressView()
                        } else {
                            Image(systemName: "square.and.arrow.down")
                        }
                    }
                    .disabled(attended.items.isEmpty || isExporting)
                    .accessibilityLabel("이미지로 저장")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("닫기") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showsExportOptions, onDismiss: startPendingExport) {
            AttendedExportOptionsView(items: attended.sortedItems) { groups, format in
                pendingExport = (groups, format)
            }
        }
        .alert("이미지 저장", isPresented: Binding(
            get: { exportMessage != nil },
            set: { if !$0 { exportMessage = nil } }
        )) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(exportMessage ?? "")
        }
    }

    private func yearHeader(_ year: Int, count: Int) -> some View {
        let isExpanded = !collapsedYears.contains(year)
        return Button {
            withAnimation {
                if isExpanded {
                    collapsedYears.insert(year)
                } else {
                    collapsedYears.remove(year)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(String(year) + "년")
                    .font(.headline)
                    .foregroundStyle(Color.pptnzPink)
                Text("\(count)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                    .foregroundStyle(Color.pptnzPink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func startPendingExport() {
        guard let export = pendingExport else { return }
        pendingExport = nil
        Task { await exportImages(export.groups, format: export.format) }
    }

    /// 선택한 범위/형식으로 이미지를 만들어 사진 앱에 한 번에 저장한다.
    private func exportImages(_ groups: [AttendedExporter.Group], format: AttendedExporter.Format) async {
        isExporting = true
        defer { isExporting = false }
        let images = AttendedExporter.renderImages(groups: groups, format: format)
        switch await AttendedExporter.saveToPhotos(images) {
        case .saved(let count):
            exportMessage = "\(count)장의 이미지를 사진 앱에 저장했어요."
        case .denied:
            exportMessage = "사진 저장 권한이 없어요. 설정 > 개인정보 보호 > 사진에서 이 앱의 '사진 추가' 권한을 허용해 주세요."
        case .failed:
            exportMessage = "이미지를 저장하지 못했어요. 잠시 후 다시 시도해 주세요."
        }
    }
}

#Preview {
    AttendedView()
}
