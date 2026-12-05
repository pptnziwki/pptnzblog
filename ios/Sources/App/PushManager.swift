import FirebaseCore
import FirebaseMessaging
import UIKit

/// 서버(GitHub Actions)가 보내는 원격 푸시(FCM)를 담당한다.
/// 앱은 "blog" / "news" 토픽을 구독하기만 하면 되고, 발송은 send_push.py가 한다.
///
/// `GoogleService-Info.plist`가 앱에 없으면 아무것도 하지 않고, 기존의
/// 백그라운드 새로고침 로컬 알림(BackgroundRefresh/NewsNotifier)이 그대로 동작한다.
final class PushManager: NSObject, MessagingDelegate {
    static let shared = PushManager()

    private static let topics = ["blog", "news"]
    private static let activeKey = "remotePushActive"

    private static var sharedDefaults: UserDefaults? {
        UserDefaults(suiteName: PostsRepository.appGroupID)
    }

    /// 원격 푸시 구독이 성공한 상태인지. 참이면 새 글/새 소식 로컬 알림은 보내지 않는다. (중복 방지)
    static var isActive: Bool {
        sharedDefaults?.bool(forKey: activeKey) ?? false
    }

    private var isConfigured = false

    private override init() {}

    func configureIfAvailable() {
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else {
            Self.sharedDefaults?.set(false, forKey: Self.activeKey)
            return
        }
        FirebaseApp.configure()
        isConfigured = true
        Messaging.messaging().delegate = self
        UIApplication.shared.registerForRemoteNotifications()
    }

    func didRegister(deviceToken: Data) {
        guard isConfigured else { return }
        Messaging.messaging().apnsToken = deviceToken
        syncSubscriptions()
    }

    /// 알림 허용 설정에 맞춰 토픽을 구독/해지한다.
    func syncSubscriptions() {
        // APNs 토큰이 오기 전에는 구독할 수 없다. 토큰이 오면 다시 불린다.
        guard isConfigured, Messaging.messaging().apnsToken != nil else { return }
        let enabled = NotificationSettings.shared.notificationsEnabled
        Task {
            do {
                for topic in Self.topics {
                    if enabled {
                        try await Messaging.messaging().subscribe(toTopic: topic)
                    } else {
                        try await Messaging.messaging().unsubscribe(fromTopic: topic)
                    }
                }
                Self.sharedDefaults?.set(enabled, forKey: Self.activeKey)
            } catch {
                // 실패하면 로컬 알림 방식을 계속 쓰고, 다음 실행 때 다시 시도한다.
                print("푸시 토픽 구독 설정 실패: \(error.localizedDescription)")
            }
        }
    }

    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        syncSubscriptions()
    }
}

/// APNs 기기 토큰을 받으려면 UIApplicationDelegate가 필요하다.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        PushManager.shared.configureIfAvailable()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        PushManager.shared.didRegister(deviceToken: deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("원격 알림 등록 실패: \(error.localizedDescription)")
    }
}
