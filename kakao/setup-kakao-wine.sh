#!/usr/bin/env bash
# Wine 카카오톡 설정: 한글 글꼴·입력, HiDPI 글자 크기, 이모지 표시
# 사용법: ./setup-kakao-wine.sh            (기본 prefix ~/.wine-kakao, DPI 192)
#         DPI=160 WINEPREFIX=~/.wine-x ./setup-kakao-wine.sh
# 카카오톡이 실행 중이면 종료되고, 설정은 다음 실행부터 적용된다.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
export WINEPREFIX="${WINEPREFIX:-$HOME/.wine-kakao}"
DPI="${DPI:-192}"
INSTALL_LAUNCHER="${INSTALL_LAUNCHER:-1}"

log()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
die()  { printf '\n\033[1;31m[ERROR] %s\033[0m\n' "$*" >&2; exit 1; }

log "0. 확인"
command -v wine >/dev/null || die "wine 없음 → sudo apt install wine winetricks"
[[ -f "$WINEPREFIX/system.reg" ]] || die "Wine prefix 없음: $WINEPREFIX (먼저 카카오톡을 설치하세요)"
locale -a | grep -qi '^ko_KR.utf8' || die "ko_KR.UTF-8 로케일 없음 → sudo locale-gen ko_KR.UTF-8"
font_file() { fc-match -f '%{file}' "$1"; }
NANUM=$(font_file 'NanumGothic:style=Regular'); NANUM_BOLD=$(font_file 'NanumGothic:style=Bold')
[[ "$NANUM" == *NanumGothic* ]] || die "나눔고딕 없음 → sudo apt install fonts-nanum"
[[ "$(fc-match -f '%{family}' Symbola)" == Symbola* ]] || die "Symbola 없음 → sudo apt install fonts-symbola"
SYMBOLA=$(font_file Symbola)
PY=""
for p in python3 /usr/bin/python3; do "$p" -c 'import fontTools' 2>/dev/null && { PY=$p; break; }; done
[[ -n "$PY" ]] || die "fontTools 없음 → sudo apt install python3-fonttools"

[[ -f "$WINEPREFIX/drive_c/Program Files/Kakao/KakaoTalk/KakaoTalk.exe" ]] \
  || echo "⚠ 카카오톡이 아직 설치되지 않았습니다. 설정은 그대로 진행합니다."

# 카카오톡을 종료해야 레지스트리 변경이 덮어써지지 않는다 (Ubuntu는 wineserver가 PATH에 없음)
WINESERVER=$(command -v wineserver || ls /usr/lib/*/wine/wineserver /usr/lib/wine/wineserver /opt/wine*/bin/wineserver 2>/dev/null | head -1 || true)
[[ -n "$WINESERVER" ]] && { "$WINESERVER" -k 2>/dev/null || true; sleep 2; }

# 한글 값 이름을 레지스트리에 제대로 쓰려면 한국어 로케일로 실행해야 한다
export LANG=ko_KR.UTF-8 LC_ALL=ko_KR.UTF-8 WINEDEBUG=-all
reg() { wine reg add "$@" /f >/dev/null; }

log "1. 한글 글꼴 대체 (굴림·돋움·맑은 고딕 → 나눔고딕, 바탕·궁서 → 나눔명조)"
R='HKCU\Software\Wine\Fonts\Replacements'
for f in "굴림" "굴림체" "돋움" "돋움체" "맑은 고딕" "새굴림" "Gulim" "GulimChe" "Dotum" "DotumChe" "Malgun Gothic" "New Gulim"; do
  reg "$R" /v "$f" /t REG_SZ /d "NanumGothic"
done
for f in "바탕" "바탕체" "궁서" "Batang" "BatangChe" "Gungsuh"; do
  reg "$R" /v "$f" /t REG_SZ /d "NanumMyeongjo"
done
reg "$R" /v "Apple Color Emoji" /t REG_SZ /d "Symbola"

log "2. 글자 크기 (DPI $DPI) · 글꼴 부드럽게"
D='HKCU\Control Panel\Desktop'
reg "$D" /v LogPixels /t REG_DWORD /d "$DPI"
reg 'HKLM\System\CurrentControlSet\Hardware Profiles\Current\Software\Fonts' /v LogPixels /t REG_DWORD /d "$DPI"
reg "$D" /v FontSmoothing /t REG_SZ /d 2
reg "$D" /v FontSmoothingType /t REG_DWORD /d 2
reg "$D" /v FontSmoothingGamma /t REG_DWORD /d 1400
reg "$D" /v FontSmoothingOrientation /t REG_DWORD /d 1

log "3. 이모지 글꼴"
FD="$WINEPREFIX/drive_c/windows/Fonts"
# Segoe UI Emoji/Symbol: GDI+는 실제 설치된 이름만 찾으므로 Symbola 사본을 그 이름으로 설치
"$PY" -I "$HERE/make-segoe-emoji.py" "$SYMBOLA" "$FD"
# 나눔고딕 + 이모지: Wine은 U+10000 이상(😊 등)을 대체 글꼴로 넘기지 못하므로 본문 글꼴에 직접 넣는다
"$PY" -I "$HERE/make-emoji-font.py" "$NANUM" "$SYMBOLA" "$FD/NanumGothic-emoji.ttf"
"$PY" -I "$HERE/make-emoji-font.py" "$NANUM_BOLD" "$SYMBOLA" "$FD/NanumGothicBold-emoji.ttf"
K='HKLM\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
reg "$K" /v "Segoe UI Emoji (TrueType)" /t REG_SZ /d seguiemj.ttf
reg "$K" /v "Segoe UI Symbol (TrueType)" /t REG_SZ /d seguisym.ttf
reg "$K" /v "NanumGothic (TrueType)" /t REG_SZ /d NanumGothic-emoji.ttf
reg "$K" /v "NanumGothic Bold (TrueType)" /t REG_SZ /d NanumGothicBold-emoji.ttf

log "4. 대체 글꼴 연결 (기호 이모지 ☺✌ 등)"
L='HKLM\Software\Microsoft\Windows NT\CurrentVersion\FontLink\SystemLink'
EMO='seguiemj.ttf,Segoe UI Emoji\0Symbola_hint.ttf,Symbola\0Symbola.ttf,Symbola'
KO='NanumGothic.ttf,NanumGothic'
# Wine은 글꼴 연결을 현재 로케일의 가족 이름(나눔고딕)으로 찾으므로 한글·영문 이름 모두 등록
for f in "나눔고딕" "NanumGothic" "Noto Sans CJK KR" "나눔바른고딕" "NanumBarunGothic" \
         "맑은 고딕" "Malgun Gothic" "굴림" "Gulim" "돋움" "Dotum"; do
  reg "$L" /v "$f" /t REG_MULTI_SZ /d "$EMO"
done
for f in "Segoe UI" "Arial" "MS Shell Dlg" "MS Shell Dlg 2"; do
  reg "$L" /v "$f" /t REG_MULTI_SZ /d "$KO\\0$EMO"
done

if [[ "$INSTALL_LAUNCHER" == 1 ]]; then
  log "5. 실행기 설치 (~/.local/bin/kakaotalk)"
  mkdir -p "$HOME/.local/bin"
  install -m 755 "$HERE/kakaotalk" "$HOME/.local/bin/kakaotalk"
  # Wine이 만든 앱 메뉴 항목이 새 실행기를 쓰도록
  while IFS= read -r f; do
    [[ -f "$f.bak" ]] || cp "$f" "$f.bak"
    sed -i "s|^Exec=.*|Exec=$HOME/.local/bin/kakaotalk|" "$f"
    echo "  메뉴 항목 수정: $f"
  done < <(grep -rlE '^Name=(카카오톡|KakaoTalk)$' --include='*.desktop' "$HOME/.local/share/applications/wine" 2>/dev/null || true)

  log "6. 이미지 붙여넣기 도우미 (로그인 시 자동 실행)"
  if /usr/bin/python3 -c "import gi; gi.require_version('Gtk','3.0')" 2>/dev/null; then
    install -m 755 "$HERE/clipboard-image-bridge.py" "$HOME/.local/bin/clipboard-image-bridge"
    mkdir -p "$HOME/.config/autostart"
    cat > "$HOME/.config/autostart/clipboard-image-bridge.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Clipboard image bridge (Wine)
Comment=복사한 이미지를 Wine 앱에 붙여넣을 수 있게 BMP 형식도 제공
Exec=$HOME/.local/bin/clipboard-image-bridge
X-GNOME-Autostart-enabled=true
NoDisplay=true
EOF
    pkill -f clipboard-image-bridge 2>/dev/null || true
    setsid "$HOME/.local/bin/clipboard-image-bridge" >/dev/null 2>&1 &
    echo "  설치·실행: ~/.local/bin/clipboard-image-bridge"
  else
    echo "⚠ python3-gi(GTK3) 없음 → 이미지 붙여넣기 도우미를 건너뜁니다 (sudo apt install python3-gi gir1.2-gtk-3.0)"
  fi
fi

log "완료"
echo "카카오톡을 실행하세요: kakaotalk  (또는 앱 메뉴의 카카오톡)"
