# linux-desktop-apps

Linux용 데스크톱 앱이 없는 서비스를 Ubuntu/Debian에서 쓰기 위한 패키징 스크립트 모음입니다.
Ubuntu 26.04 (x86_64)에서 확인했습니다.

| 폴더 | 내용 | 받는 방법 |
|---|---|---|
| [`notion/`](notion/) | Notion 공식 Windows 설치 파일을 `.deb`로 다시 포장하는 스크립트 | 스크립트로 직접 빌드 (Notion 앱은 포함하지 않음) |
| [`instagram/`](instagram/) | instagram.com을 독립 창으로 띄우는 Electron 앱 | Releases의 `.deb` 또는 직접 빌드 |
| [`kakao/`](kakao/) | Wine 카카오톡의 한글 깨짐·입력·작은 글씨·이모지·이미지 붙여넣기 문제를 고치는 설정 스크립트 | 스크립트 실행 (카카오톡은 포함하지 않음) |

Notion과 Instagram 패키지는 모두 Ubuntu 24.04 이후의 AppArmor 제한(일반 사용자의 user namespace 차단)에 대응하는
AppArmor 프로필을 함께 설치하므로, 설치 후 바로 Chromium 샌드박스가 켜진 상태로 실행됩니다.

## 주의

- 이 저장소는 Notion, Meta(Instagram), Kakao와 관계없는 비공식 프로젝트입니다.
- Notion 앱은 Notion의 저작물이라 이 저장소에 넣지 않았습니다. 설치 파일은 각자 공식 사이트에서 받아 빌드하고,
  빌드한 `.deb`는 다른 사람에게 배포하지 마세요.

## 라이선스

이 저장소의 스크립트와 코드는 [MIT 라이선스](LICENSE)를 따릅니다.
Notion 앱, Electron/Chromium, Instagram 상표와 아이콘, 카카오톡, 나눔고딕·Symbola 글꼴은 각 권리자의 라이선스를 따릅니다.
