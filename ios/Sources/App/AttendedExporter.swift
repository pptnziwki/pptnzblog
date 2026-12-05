import Photos
import SwiftUI
import UIKit

/// 다녀온 공연 목록을 이미지로 내보낸다.
/// - 범위: 전체(제목 "2021 ~ 2026") 또는 연도별(연도마다 따로, 제목 "2026")
/// - 형식: 3:4 비율 여러 장, 또는 길게 이어붙인 한 장
enum AttendedExporter {
    /// 한 장의 논리 크기(3:4). 3배 스케일로 렌더링해서 1080x1440 이미지가 된다.
    static let pageSize = CGSize(width: 360, height: 480)
    /// 길게 이어붙인 이미지의 최대 세로 픽셀. 넘으면 해상도를 낮춰서 메모리 초과를 막는다.
    private static let maxLongImagePixels: CGFloat = 16000

    enum Format: String, CaseIterable, Identifiable {
        case pages = "3:4 여러 장"
        case long = "한 장으로 이어서"

        var id: String { rawValue }
    }

    /// 제목 하나로 묶여 내보내는 단위.
    struct Group {
        let title: String
        let items: [NewsItem]
    }

    /// 전체를 하나의 묶음으로. 제목은 "처음 연도 ~ 마지막 연도".
    static func allGroup(_ items: [NewsItem]) -> [Group] {
        let years = items.map(\.year)
        guard let first = years.min(), let last = years.max() else { return [] }
        let title = first == last ? String(first) : "\(String(first)) ~ \(String(last))"
        return [Group(title: title, items: oldestFirst(items))]
    }

    /// 선택한 연도마다 하나의 묶음. 오래된 연도가 먼저.
    static func yearGroups(_ items: [NewsItem], years: Set<Int>) -> [Group] {
        years.sorted().compactMap { year in
            let matched = items.filter { $0.year == year }
            return matched.isEmpty ? nil : Group(title: String(year), items: oldestFirst(matched))
        }
    }

    /// 화면의 모아보기는 최신순이지만, 저장 이미지는 오래된 공연(1월)부터 읽히게 한다.
    private static func oldestFirst(_ items: [NewsItem]) -> [NewsItem] {
        items.sorted { $0.sortKey < $1.sortKey }
    }

    static func imageCount(_ groups: [Group], format: Format) -> Int {
        switch format {
        case .pages: return groups.reduce(0) { $0 + paginate($1.items).count }
        case .long: return groups.count
        }
    }

    enum Layout {
        static let padding: CGFloat = 22
        static let headerHeight: CGFloat = 50
        static let footerHeight: CGFloat = 16
        static let sectionSpacing: CGFloat = 12
        static let rowSpacing: CGFloat = 10
        static let dateWidth: CGFloat = 66
        static let columnSpacing: CGFloat = 8
        static let contentFont = UIFont.systemFont(ofSize: 13)
        static let maxLines = 3

        /// 항목들이 들어갈 수 있는 세로 영역.
        static var bodyHeight: CGFloat {
            pageSize.height - padding * 2 - headerHeight - footerHeight - sectionSpacing * 2
        }

        /// 본문 글자가 차지하는 가로 폭.
        static var contentWidth: CGFloat {
            pageSize.width - padding * 2 - dateWidth - columnSpacing
        }
    }

    // MARK: - 페이지 나누기

    /// 항목 하나가 차지하는 높이. 화면에 그려질 글자와 같은 폰트로 줄 수를 직접 재서,
    /// 렌더링 결과와 어긋나지 않게 한다.
    static func rowHeight(for item: NewsItem) -> CGFloat {
        let font = Layout.contentFont
        let bounds = (item.content as NSString).boundingRect(
            with: CGSize(width: Layout.contentWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font],
            context: nil
        )
        let maxHeight = font.lineHeight * CGFloat(Layout.maxLines)
        return ceil(min(bounds.height, maxHeight)) + 2
    }

    /// 항목을 순서대로 채우다가 넘치면 다음 페이지로 넘긴다.
    static func paginate(_ items: [NewsItem]) -> [[NewsItem]] {
        var pages: [[NewsItem]] = []
        var current: [NewsItem] = []
        var used: CGFloat = 0
        for item in items {
            let height = rowHeight(for: item)
            let needed = current.isEmpty ? height : height + Layout.rowSpacing
            if !current.isEmpty, used + needed > Layout.bodyHeight {
                pages.append(current)
                current = []
                used = 0
            }
            used += current.isEmpty ? height : height + Layout.rowSpacing
            current.append(item)
        }
        if !current.isEmpty { pages.append(current) }
        return pages
    }

    // MARK: - 렌더링

    @MainActor
    static func renderImages(groups: [Group], format: Format) -> [UIImage] {
        groups.flatMap { group -> [UIImage] in
            switch format {
            case .pages:
                let pages = paginate(group.items)
                return pages.enumerated().compactMap { index, pageItems in
                    render(
                        AttendedExportPage(
                            title: group.title, items: pageItems, totalCount: group.items.count,
                            page: index + 1, pageCount: pages.count, isLong: false
                        ),
                        scale: 3
                    )
                }
            case .long:
                let estimatedHeight = longHeight(of: group.items)
                let page = AttendedExportPage(
                    title: group.title, items: group.items, totalCount: group.items.count,
                    page: 1, pageCount: 1, isLong: true
                )
                return [render(page, scale: min(3, maxLongImagePixels / estimatedHeight))].compactMap { $0 }
            }
        }
    }

    @MainActor
    private static func render(_ page: AttendedExportPage, scale: CGFloat) -> UIImage? {
        let renderer = ImageRenderer(content: page)
        renderer.scale = scale
        return renderer.uiImage
    }

    /// 한 장으로 이어붙였을 때의 대략적인 높이.
    private static func longHeight(of items: [NewsItem]) -> CGFloat {
        let rows = items.reduce(0) { $0 + rowHeight(for: $1) + Layout.rowSpacing }
        let chrome = Layout.padding * 2 + Layout.headerHeight + Layout.footerHeight + Layout.sectionSpacing * 2
        return max(pageSize.height, rows + chrome)
    }

    // MARK: - 사진 앱에 저장

    enum SaveResult {
        case saved(Int)
        case denied
        case failed
    }

    /// 만든 이미지를 한 번에 사진 앱에 저장한다. (추가 전용 권한만 요청)
    static func saveToPhotos(_ images: [UIImage]) async -> SaveResult {
        guard !images.isEmpty else { return .failed }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        do {
            let now = Date()
            try await PHPhotoLibrary.shared().performChanges {
                // 사진 앱에서도 1페이지(오래된 공연)가 앞에 오도록 생성 시각을 순서대로 준다.
                for (index, image) in images.enumerated() {
                    PHAssetChangeRequest.creationRequestForAsset(from: image).creationDate =
                        now.addingTimeInterval(TimeInterval(index - images.count))
                }
            }
            return .saved(images.count)
        } catch {
            return .failed
        }
    }
}

/// 내보내기 이미지 한 장. 실제 화면에는 쓰이지 않고 `ImageRenderer`로만 그린다.
struct AttendedExportPage: View {
    let title: String
    let items: [NewsItem]
    /// 이 묶음(전체 또는 한 연도)의 공연 수.
    let totalCount: Int
    let page: Int
    let pageCount: Int
    /// 참이면 항목 수만큼 길어지는 한 장, 거짓이면 3:4 고정 크기.
    let isLong: Bool

    private typealias Layout = AttendedExporter.Layout

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.sectionSpacing) {
            header
                .frame(height: Layout.headerHeight, alignment: .topLeading)

            VStack(alignment: .leading, spacing: Layout.rowSpacing) {
                ForEach(items) { item in
                    HStack(alignment: .top, spacing: Layout.columnSpacing) {
                        Text(item.date)
                            .font(.system(size: 11))
                            .foregroundStyle(Color.pptnzInk.opacity(0.55))
                            .frame(width: Layout.dateWidth, alignment: .leading)
                            .padding(.top, 1)
                        Text(item.content)
                            .font(.system(size: Layout.contentFont.pointSize))
                            .foregroundStyle(Color.pptnzInk)
                            .lineLimit(Layout.maxLines)
                            .frame(width: Layout.contentWidth, alignment: .leading)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: isLong ? nil : Layout.bodyHeight, alignment: .topLeading)

            footer
                .frame(height: Layout.footerHeight)
        }
        .padding(Layout.padding)
        .frame(width: AttendedExporter.pageSize.width)
        .frame(
            minHeight: AttendedExporter.pageSize.height,
            maxHeight: isLong ? nil : AttendedExporter.pageSize.height,
            alignment: .top
        )
        .fixedSize(horizontal: false, vertical: true)
        .background(Color.pptnzBackground)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 20)
                // 모아보기의 연도 헤더와 같은 모양: 분홍 제목 옆에 작은 회색 숫자
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(title)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.pptnzPink)
                    Text(String(totalCount))
                        .font(.system(size: 14))
                        .foregroundStyle(Color.pptnzInk.opacity(0.45))
                }
            }
            Spacer()
            if pageCount > 1 {
                Text("\(page) / \(pageCount)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.pptnzInk.opacity(0.55))
            }
        }
    }

    private var footer: some View {
        HStack {
            Spacer()
            Text("pptnz.net")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Color.pptnzCoral)
        }
    }
}
