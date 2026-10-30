# Instagram 데스크톱 (리눅스)

instagram.com을 독립된 창으로 띄우는 작은 Electron 앱입니다. Meta의 공식 앱이 아니며,
웹사이트를 그대로 보여주는 것이라 기능은 웹판과 같습니다.

Ubuntu 26.04에서 확인했습니다 (x86_64).

## 설치

이 저장소의 **Releases**에서 `instagram-desktop_1.0.0_amd64.deb`와 `SHA256SUMS`를 받습니다.

받은 파일이 손상되지 않았는지 확인한 뒤 설치합니다:

```bash
sha256sum -c SHA256SUMS
sudo apt install ./instagram-desktop_1.0.0_amd64.deb
```

앱 메뉴의 **Instagram**으로 실행하거나 터미널에서 `instagram-desktop`을 입력합니다.

## 기능

- 로그인 상태가 유지됩니다.
- 알림, 카메라·마이크(DM 영상통화)만 허용합니다.
- 인스타그램 밖으로 나가는 링크는 기본 브라우저에서 열립니다.
- Alt+← / Alt+→로 뒤로·앞으로, Alt를 누르면 메뉴가 나옵니다.

## 삭제

```bash
sudo apt remove instagram-desktop
```

## 직접 빌드하기

이 폴더에 앱 코드(`app/main.js`)와 빌드 스크립트가 있습니다.

```bash
sudo apt install nodejs npm curl fakeroot dpkg-dev imagemagick
cd instagram
./build-instagram-deb.sh
```

결과물은 `instagram/out/`에 생깁니다.

## 참고

- 실행할 때 터미널에 `vaapi`, `Vulkan` 같은 GPU 관련 경고가 나올 수 있는데, 동작과는 관계없습니다.
- Ubuntu 24.04 이후의 AppArmor 제한 때문에, 설치할 때 `/etc/apparmor.d/instagram-desktop` 프로필을 함께 설치합니다.
