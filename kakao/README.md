# 카카오톡 (Wine) 설정

Windows용 카카오톡을 Wine으로 쓸 때 생기는 문제를 한 번에 고치는 설정 스크립트입니다.
카카오톡 자체는 포함하지 않습니다.

| 증상 | 원인 | 고치는 방법 |
|---|---|---|
| 한글이 깨짐 | Wine이 영어 로케일로 실행되고, 굴림·돋움 같은 한글 글꼴이 없음 | 한국어 로케일로 실행, 한글 글꼴을 나눔고딕/나눔명조로 대체 |
| 한글 입력이 안 됨 | 영어 로케일에서 입력한 한글이 잘못된 인코딩으로 변환됨 | 한국어 로케일 + ibus 연동으로 실행 |
| 글씨가 매우 작음 (HiDPI) | GNOME이 X 앱을 원래 해상도로 그리는데 Wine은 96 DPI | Wine DPI를 화면 배율에 맞춤 |
| 이모지가 네모로 나옴 | Wine은 컬러 이모지 글꼴을 못 그리고, 😊 같은 U+10000 이상 문자는 대체 글꼴로 넘기지 못함 | 흑백 이모지 글꼴(Symbola)을 나눔고딕 안에 합쳐서 설치 |
| 이미지 붙여넣기가 안 됨 | 스크린샷·브라우저는 이미지를 PNG로만 복사하는데, Wine은 PNG를 표준 비트맵(CF_DIB)으로 바꾸지 않음 | 이미지가 복사되면 BMP 형식도 함께 올리는 클립보드 도우미 실행 (Wine은 BMP를 CF_DIB로 변환) |

Ubuntu 26.04, Wine 10.0, ibus-hangul에서 확인했습니다.

## 1. 준비

```bash
sudo apt install wine winetricks fonts-nanum fonts-symbola python3-fonttools ibus-hangul python3-gi gir1.2-gtk-3.0
```

`locale -a`에 `ko_KR.utf8`이 없으면 `sudo locale-gen ko_KR.UTF-8`을 실행합니다.

## 2. 카카오톡 설치

카카오톡 공식 사이트(https://www.kakaocorp.com/page/service/service/KakaoTalk)에서
**Windows용** 설치 파일을 받아 전용 Wine prefix에 설치합니다.

```bash
WINEPREFIX=~/.wine-kakao LANG=ko_KR.UTF-8 wine KakaoTalk_Setup.exe
```

## 3. 설정 적용

```bash
./setup-kakao-wine.sh
```

카카오톡이 실행 중이면 종료됩니다. 끝나면 앱 메뉴의 **카카오톡** 또는 `kakaotalk` 명령으로 실행합니다.

### 글자 크기 (DPI)

기본값은 192입니다. 대략 `96 × 화면 배율`로 정하면 됩니다.

| 화면 배율 | DPI |
|---|---|
| 100% | 96 |
| 150% | 144 |
| 167% | 160 |
| 200% | 192 |

```bash
DPI=160 ./setup-kakao-wine.sh
```

다른 prefix를 쓴다면 `WINEPREFIX=~/.wine-xxx ./setup-kakao-wine.sh`처럼 지정합니다.

## 무엇을 바꾸나

- **레지스트리**: 글꼴 대체, DPI, 글꼴 부드럽게, 대체 글꼴 연결(FontLink)
- **prefix의 `C:\windows\Fonts`**: `seguiemj.ttf`, `seguisym.ttf`(이름만 바꾼 Symbola),
  `NanumGothic-emoji.ttf`, `NanumGothicBold-emoji.ttf`(나눔고딕 + Symbola 이모지)
- **`~/.local/bin/kakaotalk`**: 한국어 로케일과 ibus로 카카오톡을 실행하는 스크립트
- **앱 메뉴 항목**: Wine이 만든 `카카오톡.desktop`이 위 실행기를 쓰도록 수정 (원본은 `.bak`으로 보관)
- **`~/.local/bin/clipboard-image-bridge`**: 이미지 붙여넣기용 클립보드 도우미.
  `~/.config/autostart/clipboard-image-bridge.desktop`으로 로그인 시 자동 실행되고, 실행기도 꺼져 있으면 켭니다.
  끄려면 이 autostart 파일을 지우면 됩니다.

시스템 글꼴과 시스템 Wine 설정은 건드리지 않습니다.

## 한계

- 이모지는 **흑백**으로 보입니다. Wine이 컬러 이모지 글꼴을 그리지 못하기 때문입니다.
- 합친 글꼴 파일은 나눔고딕과 Symbola의 라이선스를 따르므로 이 저장소에 넣지 않고, 스크립트가 각자의 PC에서 만듭니다.
- 카카오톡 자체 버그(창 깜빡임 등)는 이 스크립트로 고쳐지지 않을 수 있습니다.

## 파일

| 파일 | 내용 |
|---|---|
| `setup-kakao-wine.sh` | 설정 전체를 적용 |
| `kakaotalk` | 실행기 |
| `make-emoji-font.py` | 나눔고딕에 Symbola 이모지를 합친 글꼴 생성 |
| `make-segoe-emoji.py` | Symbola를 `Segoe UI Emoji`/`Segoe UI Symbol` 이름으로 복사 |
| `clipboard-image-bridge.py` | 복사한 이미지를 BMP 형식으로도 제공하는 클립보드 도우미 |
