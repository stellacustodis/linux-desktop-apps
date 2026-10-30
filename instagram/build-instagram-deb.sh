#!/usr/bin/env bash
# instagram.com Electron 래퍼 → Linux .deb (개인 사용 전용)
# 사용법: ./build-instagram-deb.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
WORK="$ROOT/work"
OUT="$ROOT/out"
ELECTRON_VER="${ELECTRON_VER:-44.9.1}"
APP_VER="1.0.0"

log()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
die()  { printf '\n\033[1;31m[ERROR] %s\033[0m\n' "$*" >&2; exit 1; }
need() { command -v "$1" >/dev/null || die "'$1' 없음 → sudo apt install $2"; }

log "0. 필수 도구 확인"
need node nodejs
need npm npm
need curl curl
need fakeroot fakeroot
need dpkg-deb dpkg-dev

rm -rf "$WORK" "$OUT" && mkdir -p "$WORK/app" "$OUT"

log "1. 앱 소스 준비"
cp "$ROOT/app/main.js" "$WORK/app/"
cat > "$WORK/app/package.json" <<EOF
{
  "name": "instagram-desktop",
  "productName": "Instagram",
  "version": "$APP_VER",
  "description": "Instagram (web wrapper, personal use)",
  "homepage": "https://www.instagram.com",
  "author": { "name": "local", "email": "local@localhost" },
  "main": "main.js"
}
EOF

log "2. 아이콘 받기"
ICON="$WORK/app/icon.png"
curl -fsSL "https://www.google.com/s2/favicons?domain=instagram.com&sz=256" -o "$ICON" \
  && file "$ICON" | grep -q 'PNG image' \
  || { rm -f "$ICON"; echo "아이콘 다운로드 실패(기본 아이콘 사용)"; }
# electron-builder는 256px 이상을 요구 (favicon은 180px로 오는 경우가 있음)
if [[ -f "$ICON" ]]; then
  if command -v convert >/dev/null; then
    convert "$ICON" -resize 512x512 "$ICON"
  else
    rm -f "$ICON"; echo "imagemagick 없음 → 기본 아이콘 사용"
  fi
fi

log "3. 설치 스크립트 (Ubuntu 24.04+ AppArmor userns 제한 대응)"
cat > "$WORK/after-install.sh" <<'SH'
#!/bin/bash
if type update-alternatives >/dev/null 2>&1; then
    if [ -L '/usr/bin/${executable}' -a -e '/usr/bin/${executable}' -a "`readlink '/usr/bin/${executable}'`" != '/etc/alternatives/${executable}' ]; then
        rm -f '/usr/bin/${executable}'
    fi
    update-alternatives --install '/usr/bin/${executable}' '${executable}' '/opt/${sanitizedProductName}/${executable}' 100 || ln -sf '/opt/${sanitizedProductName}/${executable}' '/usr/bin/${executable}'
else
    ln -sf '/opt/${sanitizedProductName}/${executable}' '/usr/bin/${executable}'
fi

if [ -d /etc/apparmor.d ] && hash apparmor_parser 2>/dev/null; then
    cat > '/etc/apparmor.d/${executable}' <<'EOF'
abi <abi/4.0>,
include <tunables/global>

profile ${executable} /opt/${sanitizedProductName}/${executable} flags=(unconfined) {
  userns,
  include if exists <local/${executable}>
}
EOF
    apparmor_parser -r '/etc/apparmor.d/${executable}' || chmod 4755 '/opt/${sanitizedProductName}/chrome-sandbox'
else
    chmod 4755 '/opt/${sanitizedProductName}/chrome-sandbox' || true
fi

hash update-desktop-database 2>/dev/null && update-desktop-database /usr/share/applications || true
SH
cat > "$WORK/after-remove.sh" <<'SH'
#!/bin/bash
if type update-alternatives >/dev/null 2>&1; then
    update-alternatives --remove '${executable}' '/usr/bin/${executable}'
else
    rm -f '/usr/bin/${executable}'
fi
if [ "$1" = remove -o "$1" = purge ] && [ -f '/etc/apparmor.d/${executable}' ]; then
    hash apparmor_parser 2>/dev/null && apparmor_parser -R '/etc/apparmor.d/${executable}' || true
    rm -f '/etc/apparmor.d/${executable}'
fi
SH

log "4. 패키징 (electron-builder → deb)"
PKG="$WORK/pkg"; mkdir -p "$PKG"
cat > "$PKG/package.json" <<EOF
{
  "name": "instagram-desktop-build",
  "version": "$APP_VER",
  "private": true,
  "devDependencies": { "electron": "$ELECTRON_VER", "electron-builder": "^25" },
  "build": {
    "appId": "local.instagram.desktop",
    "productName": "Instagram",
    "executableName": "instagram-desktop",
    "electronVersion": "$ELECTRON_VER",
    "directories": { "app": "$WORK/app", "output": "$OUT" },
    "asar": true,
    "npmRebuild": false,
    "linux": {
      "target": ["deb"],
      "category": "Network",
      $( [[ -f "$ICON" ]] && echo "\"icon\": \"$ICON\"," )
      "maintainer": "local <local@localhost>",
      "desktop": { "StartupWMClass": "Instagram" }
    },
    "deb": {
      "packageName": "instagram-desktop",
      "afterInstall": "$WORK/after-install.sh",
      "afterRemove": "$WORK/after-remove.sh",
      "depends": ["libgtk-3-0", "libnotify4", "libnss3", "libxss1", "libxtst6",
                  "xdg-utils", "libatspi2.0-0", "libuuid1", "libsecret-1-0"]
    }
  }
}
EOF
cd "$PKG"
npm i --no-audit --no-fund >/dev/null
npx electron-builder --linux deb
cd - >/dev/null

log "완료"
DEB=$(ls "$OUT"/*.deb | head -1)
ls -lh "$DEB"
cat <<EOF

다음 단계:
  1) 설치 전 테스트:    $OUT/linux-unpacked/instagram-desktop --no-sandbox
  2) 설치/재설치:       sudo apt reinstall $DEB   (처음이면 apt install)
  3) 실행:              instagram-desktop
EOF
