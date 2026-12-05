import SwiftUI

/// 인스타그램 스토리 등 외부 공유용 3:4 비율 카드.
/// 실제 화면에는 그려지지 않고, `ImageRenderer`로 오프스크린 렌더링해 이미지로만 사용한다.
struct PostShareCard: View {
    let post: Post
    /// 카드에 실제로 표시할 본문. 문단을 골라 공유하는 경우 post.content 대신 이 값을 쓴다.
    var displayText: String? = nil
    /// 사진을 함께 담는 카드일 때의 사진. `ImageRenderer`는 원격 이미지를 기다리지 않으므로 미리 불러와 넘긴다.
    var photo: UIImage? = nil

    private var bodyText: String { displayText ?? post.content }

    /// 실제로 눈에 보이는 카드 영역(3:4 비율).
    static let cardSize = CGSize(width: 320, height: 427)
    /// 그림자가 잘리지 않도록 카드 바깥에 투명 여백을 둔다.
    private static let shadowPadding: CGFloat = 24
    /// `ImageRenderer`가 렌더링할 전체 캔버스 크기(카드 + 그림자 여백).
    static var size: CGSize {
        CGSize(
            width: cardSize.width + shadowPadding * 2,
            height: cardSize.height + shadowPadding * 2
        )
    }

    var body: some View {
        ZStack {
            Color.clear

            Group {
                if let photo {
                    photoContent(photo)
                        .padding(20)
                } else {
                    textContent
                        .padding(24)
                }
            }
            .frame(width: Self.cardSize.width, height: Self.cardSize.height, alignment: .topLeading)
            .background(Color.pptnzBackground)
            .clipShape(RoundedRectangle(cornerRadius: 28))
            // 그림자가 카드 안의 사진/글자 하나하나에 번지지 않고 카드 외곽에만 생기도록 합친다.
            .compositingGroup()
            .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    private var textContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(height: 26)

            Text(post.title)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Color.pptnzPink)
                .lineLimit(3)

            Text(bodyText)
                .font(.system(size: 14))
                .foregroundStyle(Color.pptnzInk)
                .lineLimit(14)

            Spacer(minLength: 0)

            HStack {
                Text(post.date)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.pptnzInk.opacity(0.6))
                Spacer()
                Text("pptnz.net")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.pptnzCoral)
            }
        }
    }

    /// 사진 + 글 카드. 글(최대 6줄)은 필요한 만큼 차지하고, 사진은 방향에 따라 배치한다.
    private func photoContent(_ photo: UIImage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(height: 22)

            // 가로(정사각 포함) 사진은 위아래 남는 공간을 나눠 가운데에 둔다.
            if !isPortrait(photo) {
                Spacer(minLength: 0)
            }

            photoArea(photo)

            // 제목 없는 글("-")은 사진 카드에서는 제목 줄을 생략한다.
            if post.title != "-" {
                Text(post.title)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Color.pptnzPink)
                    .lineLimit(2)
                    .layoutPriority(1)
            }

            if !bodyText.isEmpty {
                Text(bodyText)
                    .font(.system(size: 13))
                    .foregroundStyle(Color.pptnzInk)
                    .lineLimit(6)
                    .layoutPriority(1)
            }

            if !isPortrait(photo) {
                Spacer(minLength: 0)
            }

            footer
        }
    }

    private func isPortrait(_ photo: UIImage) -> Bool {
        photo.size.height > photo.size.width
    }

    /// 세로 사진은 남는 공간을 꽉 채우도록 잘라 담고,
    /// 가로(정사각 포함) 사진은 잘리지 않게 원래 비율 그대로 담는다.
    @ViewBuilder
    private func photoArea(_ photo: UIImage) -> some View {
        if isPortrait(photo) {
            Color.clear
                .overlay {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: 16))
        } else {
            Image(uiImage: photo)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private var footer: some View {
        HStack {
            Text(post.date)
                .font(.system(size: 11))
                .foregroundStyle(Color.pptnzInk.opacity(0.6))
            Spacer()
            Text("pptnz.net")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Color.pptnzCoral)
        }
    }
}

@MainActor
enum PostShareCardRenderer {
    /// SwiftUI 카드를 고해상도 PNG `UIImage`로 렌더링한다. 카드 밖 배경은 투명 처리된다.
    static func render(post: Post, displayText: String? = nil, photo: UIImage? = nil) -> UIImage? {
        let renderer = ImageRenderer(content: PostShareCard(post: post, displayText: displayText, photo: photo))
        renderer.scale = 3
        renderer.isOpaque = false
        return renderer.uiImage
    }
}
