#!/usr/bin/env python3
"""
크롤링으로 새 글/새 소식이 생기면 Firebase Cloud Messaging(FCM)으로 원격 푸시를 보낸다.

앱은 "blog" / "news" 토픽을 구독하므로 서버에 기기 토큰을 저장할 필요가 없다.
GitHub Actions에서 크롤링 결과를 커밋/푸시한 다음에 실행한다.

사용법:
    python send_push.py blog <크롤링 전 posts.json> <크롤링 후 posts.json>
    python send_push.py news <크롤링 전 news.json>  <크롤링 후 news.json>
    (--dry-run 을 붙이면 보내지 않고 보낼 내용만 출력)

환경 변수 FIREBASE_SERVICE_ACCOUNT 에 서비스 계정 키(JSON 전체)가 있어야 보낸다.
(GitHub 저장소 Secrets에 등록. 없으면 아무것도 보내지 않고 정상 종료)
"""

import argparse
import json
import os
import sys
from pathlib import Path

# 한 번에 이보다 많은 "새 항목"이 생기면 실제 새 소식이 아니라
# 크롤러 규칙 변경/데이터 재생성일 가능성이 커서 보내지 않는다.
MAX_NEW_ITEMS = {"blog": 10, "news": 20}
BODY_LIMIT = 150
FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging"


def load(path: str) -> list[dict]:
    p = Path(path)
    if not p.exists():
        return []
    return json.loads(p.read_text(encoding="utf-8"))


def shorten(text: str) -> str:
    one_line = " ".join(text.split())
    return one_line if len(one_line) <= BODY_LIMIT else one_line[: BODY_LIMIT - 1] + "…"


def new_items(kind: str, before: list[dict], after: list[dict]) -> list[dict]:
    """새로 생긴 항목을 최신 것부터 돌려준다."""
    if not before:
        return []  # 비교 기준이 없으면 전부 새 것으로 오해하지 않는다.
    if kind == "blog":
        # 블로그 글 id는 증가하는 숫자
        max_before = max(int(p["id"]) for p in before)
        found = [p for p in after if int(p["id"]) > max_before]
        return sorted(found, key=lambda p: int(p["id"]), reverse=True)
    # news는 내용 해시 id. news.json은 사이트 순서(최신이 위)를 따른다.
    known = {i["id"] for i in before}
    return [i for i in after if i["id"] not in known]


def build_message(kind: str, items: list[dict]) -> dict:
    first = items[0]
    more = f" 외 {len(items) - 1}건" if len(items) > 1 else ""
    if kind == "blog":
        title = "새로운 글이 올라왔어요!"
        body = shorten(first.get("content") or first.get("title") or "새 글을 확인해 보세요.") + more
        data = {"postID": first["id"]}
    else:
        title = "새로운 소식이 올라왔어요!"
        body = shorten(f"[{first['tag'].upper()} {first['date']}] {first['content']}") + more
        data = {"newsID": first["id"]}
    return {
        "message": {
            "topic": kind,
            "notification": {"title": title, "body": body},
            "data": data,
            "apns": {"payload": {"aps": {"sound": "default"}}},
            "android": {"priority": "HIGH"},
        }
    }


def send(message: dict, service_account_json: str) -> None:
    # 실제로 보낼 때만 필요한 라이브러리 (워크플로에서 pip install google-auth requests)
    from google.auth.transport.requests import AuthorizedSession
    from google.oauth2 import service_account

    info = json.loads(service_account_json)
    credentials = service_account.Credentials.from_service_account_info(info, scopes=[FCM_SCOPE])
    url = f"https://fcm.googleapis.com/v1/projects/{info['project_id']}/messages:send"
    response = AuthorizedSession(credentials).post(url, json=message, timeout=20)
    if response.status_code != 200:
        raise RuntimeError(f"FCM 발송 실패: HTTP {response.status_code} {response.text[:300]}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("kind", choices=["blog", "news"])
    parser.add_argument("before")
    parser.add_argument("after")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    items = new_items(args.kind, load(args.before), load(args.after))
    if not items:
        print("새 항목 없음 - 푸시 안 보냄")
        return
    if len(items) > MAX_NEW_ITEMS[args.kind]:
        print(f"새 항목이 {len(items)}건이라 데이터 재생성으로 보고 푸시를 보내지 않음", file=sys.stderr)
        return

    message = build_message(args.kind, items)
    if args.dry_run:
        print(json.dumps(message, ensure_ascii=False, indent=2))
        return

    secret = os.environ.get("FIREBASE_SERVICE_ACCOUNT", "").strip()
    if not secret:
        print("FIREBASE_SERVICE_ACCOUNT 가 설정되지 않아 푸시를 건너뜀")
        return
    send(message, secret)
    print(f"푸시 발송 완료: topic={args.kind}, 새 항목 {len(items)}건")


if __name__ == "__main__":
    main()
