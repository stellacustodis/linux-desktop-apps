#!/usr/bin/env bash
# Notion Windows 설치본(NSIS) → Linux .deb 리패키징 (개인 사용 전용, 재배포 금지)
# 사용법: ./build-notion-deb.sh notion-setup-7.41.0.exe
set -euo pipefail

INSTALLER="${1:-notion-setup-7.41.0.exe}"
WORK="$(pwd)/work"
OUT="$(pwd)/out"

log()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
die()  { printf '\n\033[1;31m[ERROR] %s\033[0m\n' "$*" >&2; exit 1; }
need() { command -v "$1" >/dev/null || die "'$1' 없음 → sudo apt install $2"; }

[[ -f "$INSTALLER" ]] || die "설치 파일 없음: $INSTALLER"

# conda base의 python/compiler가 node-gyp를 꼬이게 하는 경우가 많아 시스템 경로 우선
if [[ -n "${CONDA_PREFIX:-}" ]]; then
  log "conda 환경 감지 → 이 스크립트 안에서만 conda 경로 제외"
  PATH="$(echo "$PATH" | tr ':' '\n' | grep -v -e "$CONDA_PREFIX" -e anaconda -e miniconda | paste -sd:)"
  export PATH; unset CONDA_PREFIX
fi

log "0. 필수 도구 확인"
need 7z p7zip-full
need node nodejs
need npm npm
need g++ build-essential
need make build-essential
need python3 python3
need jq jq
need fakeroot fakeroot
need dpkg-deb dpkg-dev
NODE_MAJOR=$(node -p 'process.versions.node.split(".")[0]')
(( NODE_MAJOR >= 20 )) || die "Node 20 이상 필요 (현재 $(node -v))"

rm -rf "$WORK" && mkdir -p "$WORK" "$OUT"

log "1. NSIS 설치본 압축 해제"
7z x -y "$INSTALLER" -o"$WORK/nsis" >/dev/null
PAYLOAD=$(find "$WORK/nsis" -iname 'app-64.7z' -o -iname 'app-*.7z' | head -1)
[[ -n "$PAYLOAD" ]] || { find "$WORK/nsis" -maxdepth 3 | head -50; die "app-*.7z를 찾지 못함 (위 목록 확인)"; }
echo "payload: $PAYLOAD"
7z x -y "$PAYLOAD" -o"$WORK/win" >/dev/null

ASAR=$(find "$WORK/win" -path '*resources/app.asar' | head -1)
[[ -n "$ASAR" ]] || die "app.asar를 찾지 못함"
RES_DIR=$(dirname "$ASAR")
echo "app.asar: $ASAR"

log "2. app.asar 추출"
npx --yes @electron/asar extract "$ASAR" "$WORK/app"
# asar 밖에 풀려 있던 네이티브 바이너리(app.asar.unpacked)도 합침
if [[ -d "$ASAR.unpacked" ]]; then
  cp -rn "$ASAR.unpacked/." "$WORK/app/"
fi

APP_VER=$(jq -r '.version' "$WORK/app/package.json")
APP_MAIN=$(jq -r '.main // "index.js"' "$WORK/app/package.json")
echo "Notion 버전: $APP_VER / main: $APP_MAIN"

log "3. Electron 버전 식별"
ELECTRON_VER=$(jq -r '.devDependencies.electron // .dependencies.electron // empty' "$WORK/app/package.json" | tr -d '^~')
if [[ -z "$ELECTRON_VER" ]]; then
  EXE=$(find "$WORK/win" -maxdepth 2 -iname 'Notion.exe' | head -1)
  [[ -n "$EXE" ]] && ELECTRON_VER=$(strings -n 8 "$EXE" | grep -m1 -oE 'Electron/[0-9]+\.[0-9]+\.[0-9]+' | cut -d/ -f2 || true)
fi
[[ -n "$ELECTRON_VER" ]] || die "Electron 버전을 알 수 없음. ELECTRON_VER_OVERRIDE=xx.y.z ./build-notion-deb.sh ... 로 지정하세요"
ELECTRON_VER="${ELECTRON_VER_OVERRIDE:-$ELECTRON_VER}"
echo "Electron: $ELECTRON_VER"

log "4. 네이티브 모듈 목록"
mapfile -t NODE_BINS < <(find "$WORK/app" -name '*.node' -not -path '*/test/*')
printf '  %s\n' "${NODE_BINS[@]#$WORK/app/}"
declare -A MODS=()
for b in "${NODE_BINS[@]}"; do
  d=$(dirname "$b")
  while [[ "$d" != "$WORK/app" && ! -f "$d/package.json" ]]; do d=$(dirname "$d"); done
  [[ "$d" == "$WORK/app" ]] && continue
  name=$(jq -r '.name' "$d/package.json")
  MODS["$name"]="$d"
done
echo "모듈: ${!MODS[*]}"

log "5. 네이티브 모듈 처리 (Electron $ELECTRON_VER)"
# Linux에서 실제로 필요한 건 better-sqlite3뿐. 나머지(Windows/macOS 전용)는 no-op stub으로 교체.
REBUILD="${REBUILD_MODULES:-better-sqlite3}"
mkdir -p "$WORK/rebuild" && cd "$WORK/rebuild"
[[ -f package.json ]] || npm init -y >/dev/null
echo "  electron@$ELECTRON_VER, @electron/rebuild 설치 중..."
# --no-save로 깔면 이후 npm i가 이 패키지들을 prune해 버리므로 package.json에 저장한다
timeout 600 npm i --save-dev --no-audit --no-fund "electron@$ELECTRON_VER" @electron/rebuild \
  || die "electron 설치 실패"

make_stub() {  # $1=모듈 이름, $2=모듈 경로
  local name="$1" dir="$2"
  cat > "$dir/__linux_stub.js" <<'JS'
// Linux stub: 원래 Windows/macOS 전용 네이티브 모듈. 모든 호출은 아무 일도 하지 않는다.
const noop = function () { return undefined; };
const skip = new Set(['then', 'catch', 'finally', 'toJSON', 'inspect', 'constructor', 'prototype']);
const proxy = new Proxy(noop, {
  get(_t, p) {
    if (typeof p === 'symbol' || skip.has(p)) return undefined;
    if (p === '__esModule') return false;
    if (p === 'default') return proxy;
    return proxy;
  },
  apply() { return undefined; },
  construct() { return proxy; },
});
module.exports = proxy;
JS
  local tmp; tmp=$(mktemp)
  jq '.main = "__linux_stub.js" | del(.exports) | del(.gypfile) | del(.binary)' "$dir/package.json" > "$tmp" && mv "$tmp" "$dir/package.json"
  find "$dir" -name '*.node' -delete
  echo "  - $name → stub"
}

FAILED=()
for name in "${!MODS[@]}"; do
  dir="${MODS[$name]}"
  ver=$(jq -r '.version' "$dir/package.json")
  if [[ " $REBUILD " != *" $name "* ]]; then
    make_stub "$name" "$dir"; continue
  fi
  echo "  - $name@$ver 소스 빌드 (최대 10분)"
  rm -rf "$WORK/rebuild/node_modules/$name"
  if timeout 300 npm i --save --no-audit --no-fund --ignore-scripts "$name@$ver" \
       >"$WORK/rebuild/$name.npm.log" 2>&1 \
     && timeout 600 "$WORK/rebuild/node_modules/.bin/electron-rebuild" -v "$ELECTRON_VER" -f -o "$name" -m "$WORK/rebuild" \
       2>&1 | tee "$WORK/rebuild/$name.err" | tail -5 \
     && { compgen -G "$WORK/rebuild/node_modules/$name/build/Release/*.node" >/dev/null \
          || [[ -f "$WORK/rebuild/node_modules/$name/prebuilds/linux-x64.node" ]]; }; then
    find "$dir" -name '*.node' -delete
    mkdir -p "$dir/build/Release"
    if compgen -G "$WORK/rebuild/node_modules/$name/build/Release/*.node" >/dev/null; then
      cp "$WORK/rebuild/node_modules/$name/build/Release/"*.node "$dir/build/Release/"
    else
      # better-sqlite3 13+는 N-API prebuild를 동봉 → electron-rebuild가 컴파일을 건너뛴다. 그대로 사용
      cp "$WORK/rebuild/node_modules/$name/prebuilds/linux-x64.node" "$dir/build/Release/better_sqlite3.node"
    fi
    file "$dir/build/Release/"*.node | sed 's/^/    /'
  else
    echo "    실패 → $WORK/rebuild/$name.err, $name.npm.log 확인"; FAILED+=("$name")
  fi
done
cd - >/dev/null
(( ${#FAILED[@]} == 0 )) || die "재빌드 실패: ${FAILED[*]}"

# 남은 Windows PE 바이너리 확인
log "6. Windows 바이너리 잔존 확인"
LEFT=$(find "$WORK/app" -name '*.node' -exec file {} + | grep -i 'PE32' || true)
if [[ -n "$LEFT" ]]; then
  echo "$LEFT"
  echo "⚠ 위 모듈은 Linux에서 로드되지 않습니다. 앱이 require 시 죽으면 stub이 필요합니다."
fi

log "7. 아이콘 준비"
ICON="$WORK/icon.png"
ICO=$(find "$WORK/win" "$WORK/app" -iname '*.ico' | head -1 || true)
if [[ -n "$ICO" ]] && command -v convert >/dev/null; then
  convert "${ICO}[0]" -resize 512x512 "$ICON" 2>/dev/null || true
fi
[[ -f "$ICON" ]] || { PNG=$(find "$WORK/app" -iname '*icon*.png' | sort -r | head -1 || true); [[ -n "$PNG" ]] && cp "$PNG" "$ICON"; }
[[ -f "$ICON" ]] && echo "icon: $ICON" || echo "아이콘 없음(기본 아이콘 사용)"

log "8. 패키징 (electron-builder → deb)"
PKG="$WORK/pkg"; mkdir -p "$PKG"
# electron-builder는 deb 메타데이터(homepage, author email)를 app/package.json에서 읽는다
tmp=$(mktemp)
jq '.homepage = (.homepage // "https://www.notion.so") | .author = {"name": "local", "email": "local@localhost"}' \
  "$WORK/app/package.json" > "$tmp" && mv "$tmp" "$WORK/app/package.json"
# electron-builder 기본 postinst는 root로 userns를 테스트해 chrome-sandbox의 SUID를 떼버린다.
# Ubuntu 24.04+는 AppArmor가 일반 사용자의 userns를 막으므로 그대로면 실행 즉시 FATAL로 죽는다.
# → Chrome/VS Code처럼 AppArmor 프로필로 userns를 허용하고, AppArmor가 없으면 SUID로 폴백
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

hash update-mime-database 2>/dev/null && update-mime-database /usr/share/mime || true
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

cat > "$PKG/package.json" <<EOF
{
  "name": "notion-desktop",
  "version": "$APP_VER",
  "description": "Notion (repackaged from the Windows build, personal use)",
  "author": "local <local@localhost>",
  "devDependencies": { "electron": "$ELECTRON_VER", "electron-builder": "^25" },
  "build": {
    "appId": "local.notion.desktop",
    "productName": "Notion",
    "executableName": "notion-desktop",
    "electronVersion": "$ELECTRON_VER",
    "directories": { "app": "$WORK/app", "output": "$OUT" },
    "asar": true,
    "npmRebuild": false,
    "buildDependenciesFromSource": false,
    "protocols": [{ "name": "Notion", "schemes": ["notion"] }],
    "extraResources": [{ "from": "$RES_DIR", "to": ".", "filter": ["*.png", "*.ico"] }],
    "linux": {
      "target": ["deb"],
      "category": "Office",
      $( [[ -f "$ICON" ]] && echo "\"icon\": \"$ICON\"," )
      "mimeTypes": ["x-scheme-handler/notion"],
      "maintainer": "local <local@localhost>",
      "desktop": { "StartupWMClass": "Notion" }
    },
    "deb": {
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
ls -lh "$OUT"/*.deb
if (( ${#FAILED[@]} > 0 )); then echo "재빌드 못 한 모듈: ${FAILED[*]}"; fi
cat <<EOF

다음 단계:
  1) 설치 전 테스트:    $OUT/linux-unpacked/notion-desktop --no-sandbox   (설치본은 AppArmor 프로필로 샌드박스 사용)
  2) 설치/재설치:       sudo apt reinstall $(ls "$OUT"/*.deb | head -1)
  3) 실행 후 문제 시:   notion-desktop 2>&1 | tee notion.log
EOF
