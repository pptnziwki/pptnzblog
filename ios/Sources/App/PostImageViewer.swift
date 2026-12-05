import Photos
import SwiftUI
import UIKit

/// 전체 화면 사진 뷰어를 띄울 때 넘기는 값.
struct ImageViewerRequest: Identifiable {
    let id = UUID()
    let urls: [URL]
    let startIndex: Int
}

/// 블로그 글의 사진을 전체 화면으로 본다. 좌우로 넘기고, 두 손가락/두 번 탭으로 확대하며,
/// 지금 보고 있는 사진 한 장을 사진 앱에 저장할 수 있다.
struct PostImageViewer: View {
    let urls: [URL]
    @State private var index: Int
    @State private var isSaving = false
    @State private var message: String?
    @Environment(\.dismiss) private var dismiss

    init(request: ImageViewerRequest) {
        urls = request.urls
        _index = State(initialValue: request.startIndex)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()

            TabView(selection: $index) {
                ForEach(urls.indices, id: \.self) { i in
                    ZoomableRemoteImage(url: urls[i])
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()

            HStack {
                circleButton(systemImage: "xmark", label: "닫기") { dismiss() }
                Spacer()
                if urls.count > 1 {
                    Text("\(index + 1) / \(urls.count)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                }
                Spacer()
                if isSaving {
                    ProgressView()
                        .tint(.white)
                        .frame(width: 44, height: 44)
                } else {
                    circleButton(systemImage: "square.and.arrow.down", label: "사진 저장") {
                        Task { await saveCurrent() }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .alert("사진 저장", isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
    }

    private func circleButton(systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color.white.opacity(0.18)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func saveCurrent() async {
        guard urls.indices.contains(index) else { return }
        isSaving = true
        defer { isSaving = false }
        switch await PhotoSaver.save(from: urls[index]) {
        case .saved:
            message = "사진 앱에 저장했어요."
        case .denied:
            message = "사진 저장 권한이 없어요. 설정 > 개인정보 보호 > 사진에서 이 앱의 '사진 추가' 권한을 허용해 주세요."
        case .failed:
            message = "사진을 저장하지 못했어요. 잠시 후 다시 시도해 주세요."
        }
    }
}

/// 원격 이미지를 원본 데이터 그대로 사진 앱에 저장한다. (다시 인코딩하지 않아 GIF 움직임도 유지)
enum PhotoSaver {
    enum Result { case saved, denied, failed }

    static func save(from url: URL) async -> Result {
        guard let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? true,
              UIImage(data: data) != nil
        else { return .failed }

        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            }
            return .saved
        } catch {
            return .failed
        }
    }
}

/// 확대/축소가 되는 원격 이미지. 확대하지 않은 상태에서는 좌우 넘기기가 그대로 동작한다.
private struct ZoomableRemoteImage: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> ZoomImageScrollView {
        let view = ZoomImageScrollView()
        view.load(url)
        return view
    }

    func updateUIView(_ uiView: ZoomImageScrollView, context: Context) {}
}

private final class ZoomImageScrollView: UIScrollView, UIScrollViewDelegate {
    private let imageView = UIImageView()
    private let spinner = UIActivityIndicatorView(style: .large)
    private let failureLabel = UILabel()

    init() {
        super.init(frame: .zero)
        delegate = self
        minimumZoomScale = 1
        maximumZoomScale = 4
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never

        imageView.contentMode = .scaleAspectFit
        addSubview(imageView)

        spinner.color = .white
        spinner.startAnimating()
        addSubview(spinner)

        failureLabel.text = "사진을 불러오지 못했어요"
        failureLabel.textColor = .white
        failureLabel.font = .preferredFont(forTextStyle: .subheadline)
        failureLabel.textAlignment = .center
        failureLabel.isHidden = true
        addSubview(failureLabel)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(toggleZoom(_:)))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        if zoomScale == 1 {
            imageView.frame = CGRect(origin: .zero, size: bounds.size)
            contentSize = bounds.size
        }
        spinner.center = CGPoint(x: bounds.midX, y: bounds.midY)
        failureLabel.frame = CGRect(x: bounds.minX, y: bounds.midY - 12, width: bounds.width, height: 24)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

    func load(_ url: URL) {
        Task { @MainActor in
            let data = try? await URLSession.shared.data(from: url).0
            spinner.stopAnimating()
            guard let data else {
                failureLabel.isHidden = false
                return
            }
            let (frames, duration) = AnimatedGIFView.decodeFrames(from: data)
            if frames.count > 1 {
                imageView.image = frames.first
                imageView.animationImages = frames
                imageView.animationDuration = duration
                imageView.startAnimating()
            } else if let image = UIImage(data: data) {
                imageView.image = image
            } else {
                failureLabel.isHidden = false
            }
        }
    }

    @objc private func toggleZoom(_ gesture: UITapGestureRecognizer) {
        if zoomScale > 1 {
            setZoomScale(1, animated: true)
        } else {
            let point = gesture.location(in: imageView)
            let size = CGSize(width: bounds.width / 2.5, height: bounds.height / 2.5)
            zoom(to: CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2,
                            width: size.width, height: size.height), animated: true)
        }
    }
}
