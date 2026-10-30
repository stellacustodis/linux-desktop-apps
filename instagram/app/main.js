// Instagram 데스크톱 래퍼 (개인 사용): instagram.com을 독립 창으로 띄운다
const { app, BrowserWindow, shell, Menu, session } = require('electron');
const path = require('path');

const HOME = 'https://www.instagram.com/';
const INTERNAL = /^https:\/\/([a-z0-9-]+\.)*(instagram\.com|facebook\.com|fbcdn\.net|cdninstagram\.com)\//i;
// 기본 Electron UA를 쓰면 일부 기능이 "지원하지 않는 브라우저"로 막히므로 Chrome UA로 위장
const UA = `Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/${process.versions.chrome} Safari/537.36`;

// intent://(안드로이드 앱 열기) 같은 스킴은 무시하고 웹 링크만 외부 브라우저로 넘긴다
const openExternal = (url) => { if (/^(https?|mailto):/i.test(url)) shell.openExternal(url); };

if (!app.requestSingleInstanceLock()) app.quit();

let win;
function createWindow() {
  win = new BrowserWindow({
    width: 1100,
    height: 850,
    minWidth: 400,
    title: 'Instagram',
    icon: path.join(__dirname, 'icon.png'),
    autoHideMenuBar: true,
    webPreferences: { contextIsolation: true, sandbox: true, spellcheck: false },
  });
  win.webContents.setUserAgent(UA);
  win.loadURL(HOME);

  // 인스타그램 밖의 링크는 기본 브라우저로
  win.webContents.setWindowOpenHandler(({ url }) => {
    if (INTERNAL.test(url)) { win.loadURL(url); } else { openExternal(url); }
    return { action: 'deny' };
  });
  win.webContents.on('will-navigate', (e, url) => {
    if (!INTERNAL.test(url)) { e.preventDefault(); openExternal(url); }
  });
}

app.on('second-instance', () => {
  if (win) { if (win.isMinimized()) win.restore(); win.focus(); }
});

app.whenReady().then(() => {
  session.defaultSession.setUserAgent(UA);
  // 알림·카메라·마이크(DM 영상통화)만 허용
  session.defaultSession.setPermissionRequestHandler((_wc, perm, cb) => {
    cb(['notifications', 'media', 'fullscreen', 'clipboard-sanitized-write'].includes(perm));
  });
  Menu.setApplicationMenu(Menu.buildFromTemplate([
    { label: '보기', submenu: [
      { label: '뒤로', accelerator: 'Alt+Left', click: () => win?.webContents.navigationHistory.goBack() },
      { label: '앞으로', accelerator: 'Alt+Right', click: () => win?.webContents.navigationHistory.goForward() },
      { label: '홈', accelerator: 'Alt+Home', click: () => win?.loadURL(HOME) },
      { role: 'reload', label: '새로고침' },
      { type: 'separator' },
      { role: 'zoomIn', label: '확대' }, { role: 'zoomOut', label: '축소' }, { role: 'resetZoom', label: '원래 크기' },
      { role: 'togglefullscreen', label: '전체 화면' },
      { type: 'separator' },
      { role: 'quit', label: '종료' },
    ] },
  ]));
  createWindow();
});

app.on('window-all-closed', () => app.quit());
