<div align="center">

<img src="screenshot/readme/icon.png" width="96" alt="pptnz.net 앱 아이콘">

# pptnz.net

**페퍼톤스의 블로그와 공연 소식을 휴대폰에서 편하게 보는 앱**

![iOS](https://img.shields.io/badge/iOS-17%2B-101030?logo=apple&logoColor=white)
![Android](https://img.shields.io/badge/Android-8.0%2B-7AAAAA?logo=android&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI-WidgetKit-E88580?logo=swift&logoColor=white)
![Compose](https://img.shields.io/badge/Jetpack%20Compose-Glance-92C9DE?logo=jetpackcompose&logoColor=white)

<!-- 스크린샷 자리 -->

</div>

> 비공식 개인 팬 프로젝트입니다. 블로그 글과 사진, 공연 소식의 권리는 원저작자에게 있습니다.

<br>

## 왜 만들었나

페퍼톤스 [공식 블로그](http://peppertones.host.whoisweb.net/blog)와 [홈페이지](http://peppertones.net)는 PC 화면에 맞춰진 오래된 웹사이트입니다. 휴대폰으로는 읽기 불편하고, 새 글이 올라왔는지 알려면 직접 들어가 봐야 했습니다.

사이트를 고칠 수는 없으니, 내용을 가져와 앱에서 다시 보여주기로 했습니다. 원칙은 하나였습니다. **서버를 두지 않고, 유지비 없이 오래 돌아가게 만들 것.** 그래서 GitHub 저장소가 데이터베이스 역할을 하고, GitHub Actions가 크롤러를 돌립니다.

<br>

## 할 수 있는 것

| | iOS | Android |
|---|:---:|:---:|
| **BLOG** · 연도별 목록, 접기·펼치기, 제목·본문 검색 | ● | ● |
| 원문 그대로의 본문, 사진, GIF, 유튜브, 댓글 | ● | ● |
| 북마크, 홈 화면 위젯(랜덤 글 / 북마크함) | ● | ● |
| 사진 전체 화면 보기, 한 장씩 저장 | ● | |
| 인스타그램 스토리 카드 | ● | ● |
| └ 사진 1장 + 원하는 문단 선택, 공유 전 미리보기 | ● | |
| 글 링크 공유(미리보기 페이지) | ● | |
| **NEWS** · 연도별 공연·발매·방송 소식, 태그 필터, 검색 | ● | ● |
| 사이트에 없는 일정 직접 추가 (태그·날짜·이름·URL, 기기에만 저장) | ● | |
| 다녀온 공연 체크, 모아보기, 3:4 이미지 저장 | ● | ● |
| └ 연도별 보기, 연도별/전체 저장, 한 장으로 이어붙이기 | ● | |
| **알림** · 매일 랜덤 글(하루 최대 3번) | ● | ● |
| 새 글·새 소식: 백그라운드에서 확인 | ● | ● |
| 새 글·새 소식: 원격 푸시(FCM) | ● | |

원격 푸시는 [별도 설정](ios/PUSH_SETUP.md)이 필요합니다. 설정이 없으면 iOS도 백그라운드 확인 방식으로 동작합니다.

<br>

## 어떻게 돌아가나

```mermaid
flowchart LR
    subgraph 원본
        B[공식 블로그]
        N[peppertones.net<br>news]
    end

    subgraph GitHub
        A1[Actions<br>매시 7분]
        A2[Actions<br>매시 37분]
        P[(posts.json)]
        W[(news.json)]
        S[공유 페이지<br>GitHub Pages]
    end

    subgraph 앱
        I[iOS]
        D[Android]
    end

    B --> A1 --> P
    A1 --> S
    N --> A2 --> W
    P --> I & D
    W --> I & D
    A1 & A2 -- 새 항목이 있으면 --> F[FCM] --> I
    B -. 글을 열 때 원문 파싱 .-> I & D
```

- **목록은 JSON, 본문은 원문에서.** `posts.json`에는 목록과 새 글 감지에 필요한 가벼운 정보만 담습니다. 사진·댓글·영상은 글을 열 때 앱이 원문 페이지를 직접 읽어 옵니다. 읽기에 실패하면 JSON에 저장된 텍스트를 보여줍니다.
- **뉴스는 손으로 쓴 HTML을 정리해서.** `-live [2026/4/17-19,24-26]`처럼 적힌 소식은 공연 하루가 한 줄이 되도록 나눕니다. 도시를 한 줄에 몰아 쓴 투어 일정도 날짜별로 쪼갭니다.
- **푸시는 토픽으로.** 앱은 `blog`, `news` 토픽을 구독할 뿐이고, 기기 정보를 저장하는 서버는 없습니다. 크롤러 규칙이 바뀌어 새 항목이 한꺼번에 많이 생기면 푸시를 보내지 않습니다.

> GitHub의 예약 실행은 늦어지거나 건너뛸 때가 있습니다. 1시간 간격은 목표치이고, 알림도 그만큼 늦을 수 있습니다.

<br>

## 만들어 온 과정

전 과정을 [Claude Code](https://claude.com/claude-code)와 함께 만들었습니다. 기능을 말로 설명하고, 기기에서 써보고, 어색한 부분을 다시 짚는 식이었습니다.

| 시기 | 한 일 |
|---|---|
| **2026.08.10** | 블로그 크롤러와 iOS 앱 시작. 검색, 연도 접기, 북마크, 위젯, 알림, 스토리 공유까지 |
| **2026.08.11** | Android 앱을 iOS 기준으로 이식, 위젯과 알림 다듬기, 릴리즈 서명 설정 |
| **2026.08.14–18** | 링크 공유 페이지, 스토리 카드 구간 선택, 트위터 미리보기 |
| **2026.11.11** | NEWS 탭, 태그 필터, 투어 일정 분리, 다녀온 공연과 이미지 저장. Android에도 반영 |
| **2026.12.06** | 원격 푸시, 사진 보기·저장, 사진이 들어가는 스토리 카드, 연도별 저장, 일정 직접 추가 |

중간에 방향을 바꾼 것도 있습니다.

- **알림 방식:** 처음에는 외부 웹훅(Pushcut)을 썼다가, 외부 서비스 없이 앱의 백그라운드 새로고침으로 바꿨습니다. 그런데 휴대폰이 실행 시점을 정하다 보니 새 글 알림이 오지 않는 일이 생겨, 결국 원격 푸시를 더했습니다.
- **공지 배너:** 앱 업데이트 없이 공지를 띄우려고 넣었다가, 필요가 없어져 지웠습니다.
- **헤더 토글:** 몇 번의 커스텀 디자인을 거쳐 iOS 기본 세그먼트 컨트롤에 글자색만 바꾸는 것으로 돌아왔습니다.

<details>
<summary><b>기억에 남는 문제들</b></summary>

<br>

| 증상 | 원인과 해결 |
|---|---|
| 앱 안에서 유튜브가 `오류 153`, `152-4`로 재생되지 않음 | 임베드가 출처를 확인함. `youtube-nocookie.com`과 블로그 도메인을 referrer origin으로 지정 |
| 옛 글의 영상이 통째로 안 보임 | Flash `<object>/<embed>`나 스크립트 문자열 안에 있었음. 파서에서 따로 인식 |
| Android 위젯에 라벨만 보이고 내용이 없음 | Glance의 `Spacer` 패딩이 좁은 프레임에서 뒤 요소를 밀어냄. 텍스트에 직접 패딩 |
| Android 공유 이미지에만 그림자가 없음 | 화면 밖 캡처에는 elevation 그림자가 담기지 않음. 반투명 사각형을 겹쳐 직접 그림 |
| 트위터 카드에 썸네일이 안 뜸 | 원본 이미지가 `http`. GitHub Pages에 미러링 |
| 뉴스 항목마다 표기 방식이 제각각 | `-live`, `- tv`, `-work & live`, 날짜가 다음 줄에 있는 경우까지 정규식으로 흡수 |

</details>

<br>

## 직접 빌드하기

### iOS

[XcodeGen](https://github.com/yonaskolb/XcodeGen)으로 프로젝트를 만듭니다. `.xcodeproj`는 커밋하지 않습니다.

```bash
brew install xcodegen
```

```bash
cd ios && xcodegen generate && open PPTNZBlog.xcodeproj
```

서명과 App Group 설정은 [ios/SETUP.md](ios/SETUP.md), 원격 푸시는 [ios/PUSH_SETUP.md](ios/PUSH_SETUP.md)를 참고하세요.

### Android

```bash
cd android && ./gradlew :app:assembleDebug
```

릴리즈 서명 정보(`RELEASE_STORE_FILE` 등)는 커밋하지 않는 `android/local.properties`에서 읽습니다.

### 크롤러

```bash
pip install requests beautifulsoup4
```

```bash
python3 crawl_pptnz_blog.py && python3 crawl_pptnz_news.py
```

<br>

## 폴더 구조

```text
.
├── crawl_pptnz_blog.py      블로그 → posts.json
├── crawl_pptnz_news.py      news 탭 → news.json
├── generate_share_pages.py  글별 공유 페이지 → docs/
├── send_push.py             새 항목 → FCM 푸시
├── .github/workflows/       예약 실행 (블로그, 뉴스)
├── ios/
│   └── Sources/
│       ├── App/             화면, 알림, 파싱, 공유
│       ├── Shared/          앱과 위젯이 함께 쓰는 모델·저장소
│       └── Widget/          WidgetKit
├── android/                 Compose 앱 + Glance 위젯
└── docs/                    GitHub Pages 공유 페이지
```

<br>

## 기술

| | |
|---|---|
| iOS | SwiftUI, WidgetKit, SwiftSoup, Firebase Messaging |
| Android | Kotlin, Jetpack Compose, Glance, WorkManager, Jsoup, OkHttp |
| 수집·배포 | Python(requests, BeautifulSoup), GitHub Actions, GitHub Pages |
| 색 | 공식 블로그 스킨에서 가져온 크림 배경과 코랄·핑크·틸, 그리고 헤더의 하늘색 |
