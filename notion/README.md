# Notion 리눅스 .deb 빌더

Notion 공식 Windows 설치 파일을 받아 Ubuntu/Debian용 `.deb`로 다시 포장하는 스크립트입니다.
Notion 앱 자체는 포함돼 있지 않습니다. 설치 파일은 각자 Notion 공식 사이트에서 받아야 합니다
(Notion 프로그램은 Notion의 저작물이라 다시 포장한 결과물을 남에게 배포하면 안 됩니다).

Ubuntu 26.04 / Notion 7.41.0 (Electron 44)에서 확인했습니다. 다른 버전에서는 손볼 곳이 생길 수 있습니다.

## 1. 준비

```bash
sudo apt install p7zip-full nodejs npm build-essential python3 jq fakeroot dpkg-dev imagemagick
```

Node.js 20 이상이 필요합니다(`node -v`로 확인).

## 2. Notion 설치 파일 받기

https://www.notion.com/desktop 에서 **Windows용** 설치 파일(`Notion Setup x.y.z.exe`, 약 120MB)을 받아
이 스크립트와 같은 폴더에 둡니다.

## 3. 빌드

```bash
./build-notion-deb.sh "Notion Setup 7.41.0.exe"
```

10분 정도 걸리고, 끝나면 `out/Notion_<버전>_amd64.deb`가 생깁니다.

## 4. 설치·실행

```bash
sudo apt install ./out/Notion_7.41.0_amd64.deb
notion-desktop
```

같은 버전을 다시 설치할 때는 `install` 대신 `reinstall`을 씁니다.

## 알아둘 점

- Windows/macOS 전용 기능(진행률 표시줄, 레지스트리, 회의록 녹음 호스트 등)은 Linux에서 동작하지 않도록 비워 두었습니다.
- 자동 업데이트가 없습니다. 새 버전이 나오면 새 설치 파일로 다시 빌드하세요.
- 처음 실행하면 "로그인 시 자동 실행"이 켜집니다. 원하지 않으면 앱 설정에서 끄세요.
- Ubuntu 24.04 이후의 AppArmor 제한 때문에, 설치할 때 `/etc/apparmor.d/notion-desktop` 프로필을 함께 설치합니다
  (패키지를 지우면 같이 지워집니다).
- `out/linux-unpacked/notion-desktop`을 설치 전에 직접 실행할 때는 `--no-sandbox`를 붙여야 합니다.
