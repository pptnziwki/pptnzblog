import SwiftUI

/// `PostDetail.blocks`의 텍스트 블록을 문단 단위로 펼쳐서 보여주는 헬퍼.
enum ShareParagraphExtractor {
    static func paragraphs(from blocks: [PostContentBlock]) -> [String] {
        blocks.flatMap { block -> [String] in
            guard case .text(let text) = block else { return [] }
            return text
                .components(separatedBy: "\n\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
    }
}

/// 스토리 카드를 만드는 시트: 위에는 실제로 공유될 카드 미리보기, 아래에는 사진 1장 선택과 글 구간 선택.
///
/// - 사진이 있는 글: 사진 + (선택한) 글을 조합한 카드. 사진을 다시 탭하면 빼고 글만 담을 수 있다.
/// - 사진이 없는 글: 기존처럼 구간을 골라 글 카드를 만든다.
///
/// 구간 선택은 스포티파이 가사 공유처럼, 문단을 탭하면 시작점이 되고 다른 문단을 이어서 탭하면
/// 그 사이 구간 전체가 선택된다. 선택된 문단을 다시 탭하면 선택이 풀린다.
struct ShareComposerView: View {
    let post: Post
    let paragraphs: [String]
    let imageURLs: [URL]
    /// 선택한 글(사진 카드에서 글을 고르지 않으면 빈 문자열)과 사진.
    let onConfirm: (String, UIImage?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var anchorIndex: Int?
    @State private var selectedRange: ClosedRange<Int>?
    @State private var photoIndex: Int?
    @State private var loadedPhotos: [URL: UIImage] = [:]
    @State private var photoLoadFailed = false

    private static let cardTextLimit = 300
    private static let previewScale: CGFloat = 0.64

    init(post: Post, paragraphs: [String], imageURLs: [URL], onConfirm: @escaping (String, UIImage?) -> Void) {
        self.post = post
        self.paragraphs = paragraphs
        self.imageURLs = imageURLs
        self.onConfirm = onConfirm
        _photoIndex = State(initialValue: imageURLs.isEmpty ? nil : 0)
    }

    private var selectedPhotoURL: URL? {
        photoIndex.flatMap { imageURLs.indices.contains($0) ? imageURLs[$0] : nil }
    }

    private var selectedPhoto: UIImage? {
        selectedPhotoURL.flatMap { loadedPhotos[$0] }
    }

    private var selectedText: String {
        guard let selectedRange else { return "" }
        var text = paragraphs[selectedRange].joined(separator: "\n\n")
        if text.count > Self.cardTextLimit {
            let cutoff = text.index(text.startIndex, offsetBy: Self.cardTextLimit)
            text = String(text[..<cutoff]) + "…"
        }
        return text
    }

    /// 사진을 골랐다면 사진이 다 불러와져야, 아니라면 글 구간을 골라야 공유할 수 있다.
    private var canShare: Bool {
        selectedPhotoURL != nil ? selectedPhoto != nil : selectedRange != nil
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                preview
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !imageURLs.isEmpty {
                            photoPicker
                        }
                        if !paragraphs.isEmpty {
                            textPicker
                        }
                    }
                    .padding()
                }
            }
            .background(Color.pptnzBackground)
            .navigationTitle("스토리 카드")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("공유") {
                        onConfirm(selectedText, selectedPhoto)
                        dismiss()
                    }
                    .disabled(!canShare)
                }
            }
            .task(id: selectedPhotoURL) { await loadSelectedPhoto() }
        }
    }

    // MARK: - 미리보기

    private var preview: some View {
        VStack(spacing: 4) {
            PostShareCard(
                post: post,
                displayText: previewText,
                photo: selectedPhoto
            )
            .scaleEffect(Self.previewScale)
            .frame(
                width: PostShareCard.size.width * Self.previewScale,
                height: PostShareCard.size.height * Self.previewScale
            )
            .overlay {
                if selectedPhotoURL != nil && selectedPhoto == nil {
                    if photoLoadFailed {
                        Text("사진을 불러오지 못했어요")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ProgressView()
                    }
                }
            }
            Text("미리보기")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 8)
    }

    /// 아직 아무것도 고르지 않은 글 카드에는 안내 문구를 보여준다. (공유 버튼은 비활성 상태)
    private var previewText: String {
        if selectedRange == nil && selectedPhotoURL == nil {
            return "아래에서 담고 싶은 구간을 선택해 주세요."
        }
        return selectedText
    }

    // MARK: - 사진 선택

    private var photoPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("사진 선택 (1장)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.pptnzInk)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(imageURLs.indices, id: \.self) { index in
                        thumbnail(index)
                    }
                }
            }
        }
    }

    private func thumbnail(_ index: Int) -> some View {
        let isSelected = photoIndex == index
        return Button {
            photoIndex = isSelected ? nil : index
        } label: {
            Color.secondary.opacity(0.12)
                .frame(width: 72, height: 72)
                .overlay {
                    AsyncImage(url: imageURLs[index]) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        ProgressView()
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.pptnzCoral, lineWidth: isSelected ? 3 : 0)
                }
                .overlay(alignment: .topTrailing) {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.white, Color.pptnzCoral)
                            .padding(4)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("사진 \(index + 1)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func loadSelectedPhoto() async {
        photoLoadFailed = false
        guard let url = selectedPhotoURL, loadedPhotos[url] == nil else { return }
        if let (data, _) = try? await URLSession.shared.data(from: url), let image = UIImage(data: data) {
            loadedPhotos[url] = image
        } else if !Task.isCancelled {
            photoLoadFailed = true
        }
    }

    // MARK: - 구간 선택

    private var textPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("구간 선택")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.pptnzInk)
            if selectedPhotoURL != nil {
                Text("사진과 함께 담을 때는 카드에 6줄까지 보여요.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            LazyVStack(alignment: .leading, spacing: 10) {
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { index, paragraph in
                    Text(paragraph)
                        .font(.subheadline)
                        .foregroundStyle(Color.pptnzInk)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(isSelected(index) ? Color.pptnzPink.opacity(0.35) : Color.pptnzPink.opacity(0.08))
                        )
                        .onTapGesture { select(index) }
                }
            }
        }
    }

    private func isSelected(_ index: Int) -> Bool {
        selectedRange?.contains(index) ?? false
    }

    private func select(_ index: Int) {
        guard let anchor = anchorIndex else {
            anchorIndex = index
            selectedRange = index...index
            return
        }

        if anchor == index, selectedRange == index...index {
            // 선택된 단일 문단을 다시 탭하면 해제.
            anchorIndex = nil
            selectedRange = nil
            return
        }

        let lower = min(anchor, index)
        let upper = max(anchor, index)
        selectedRange = lower...upper
        anchorIndex = index
    }
}
