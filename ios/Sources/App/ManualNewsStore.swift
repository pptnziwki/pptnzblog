import Foundation

/// 사이트 NEWS에 없는 일정을 사용자가 직접 추가한 것. 이 기기에만 저장한다.
///
/// 목록·필터·검색·다녀온 공연이 그대로 동작하도록 크롤링한 소식과 같은 `NewsItem`으로 만든다.
final class ManualNewsStore: ObservableObject {
    static let shared = ManualNewsStore()

    @Published private(set) var items: [NewsItem]

    private let defaultsKey = "manualNewsItems"
    private let defaults = UserDefaults(suiteName: PostsRepository.appGroupID)

    private init() {
        if let data = defaults?.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode([NewsItem].self, from: data) {
            items = decoded
        } else {
            items = []
        }
    }

    /// 같은 id가 있으면 수정, 없으면 추가. 다녀온 공연에 체크해둔 사본도 함께 맞춘다.
    func save(_ item: NewsItem) {
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            items[index] = item
        } else {
            items.append(item)
        }
        persist()
        AttendedStore.shared.update(item)
    }

    func delete(_ item: NewsItem) {
        items.removeAll { $0.id == item.id }
        persist()
        AttendedStore.shared.remove(id: item.id)
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(items) {
            defaults?.set(data, forKey: defaultsKey)
        }
    }
}
