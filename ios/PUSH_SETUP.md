# 원격 푸시(FCM) 설정

크롤링에서 새 글/새 소식이 생기면 GitHub Actions(`send_push.py`)가 FCM 토픽 `blog` / `news`로
푸시를 보냅니다. 아래 설정을 마치기 전까지는 기존의 백그라운드 새로고침 알림이 그대로 동작합니다.

**1~4번을 모두 끝낸 뒤에 새 빌드를 배포하세요.** `GoogleService-Info.plist`가 들어간 앱은 새 글/새 소식
로컬 알림을 끄기 때문에, 서버 쪽 설정(3, 4번)이 빠지면 알림이 오지 않습니다.

## 1. Firebase 프로젝트 만들기

1. <https://console.firebase.google.com> → 프로젝트 추가 (Google 애널리틱스는 꺼도 됩니다)
2. 프로젝트에 **iOS 앱 추가**, 번들 ID: `com.wooyxxng.pptnzblog`
3. `GoogleService-Info.plist`를 내려받아 `ios/Sources/Resources/` 에 넣습니다. (git에는 올라가지 않습니다)

## 2. Apple 푸시 키 발급

1. <https://developer.apple.com/account> → Certificates, Identifiers & Profiles → **Keys** → `+`
2. **Apple Push Notifications service (APNs)** 체크 후 발급, `.p8` 파일 다운로드 (한 번만 받을 수 있음)
3. **Key ID**와 **Team ID**를 메모합니다.

## 3. Firebase에 APNs 키 등록

Firebase 콘솔 → 프로젝트 설정 → **Cloud Messaging** → Apple 앱 구성 → APNs 인증 키 업로드
(`.p8` 파일, Key ID, Team ID 입력)

## 4. GitHub에 서버 키 등록

1. Firebase 콘솔 → 프로젝트 설정 → **서비스 계정** → 새 비공개 키 생성 (JSON 파일)
2. GitHub 저장소 → Settings → Secrets and variables → Actions → **New repository secret**
   - Name: `FIREBASE_SERVICE_ACCOUNT`
   - Secret: JSON 파일 내용 전체 붙여넣기
3. 이 JSON 파일과 `.p8` 파일은 **절대 저장소에 커밋하지 마세요** (공개 저장소입니다).

## 5. 빌드

```bash
cd ios
xcodegen generate
open PPTNZBlog.xcodeproj
```

- `PPTNZBlog` 타겟의 Signing & Capabilities에서 Team 지정 → **Push Notifications**가 보이는지 확인
- 실기기에서 Run, 알림 허용

## 6. 테스트

Firebase 콘솔 → Messaging → 새 캠페인(알림) → 타겟을 **주제 `blog`** 로 지정해 보냅니다.
(토픽 구독자 전원에게 가므로, 새 빌드를 다른 사람에게 배포하기 전에 테스트하세요.)

서버 발송 내용은 보내지 않고 미리 볼 수 있습니다.

```bash
python3 send_push.py blog <이전 posts.json> posts.json --dry-run
```

## 한계

- 알림 시점은 크롤링 시점입니다. GitHub 스케줄은 1시간 간격 설정이어도 지연/누락될 수 있습니다.
- 안드로이드는 아직 기존 방식(백그라운드 확인)입니다.
