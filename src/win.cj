package zhex

import std.collection.*
import std.env.*

/* ==================== C 结构 ==================== */

@C
struct WNDCLASSEXW {
  var cbSize: UInt32 = 0
  var style: UInt32 = 0
  var lpfnWndProc: CPointer<Unit> = CPointer<Unit>()
  var cbClsExtra: Int32 = 0
  var cbWndExtra: Int32 = 0
  var hInstance: CPointer<Unit> = CPointer<Unit>()
  var hIcon: CPointer<Unit> = CPointer<Unit>()
  var hCursor: CPointer<Unit> = CPointer<Unit>()
  var hbrBackground: CPointer<Unit> = CPointer<Unit>()
  var lpszMenuName: CPointer<UInt16> = CPointer<UInt16>()
  var lpszClassName: CPointer<UInt16> = CPointer<UInt16>()
  var hIconSm: CPointer<Unit> = CPointer<Unit>()
}

@C
struct MSG {
  var hwnd: CPointer<Unit> = CPointer<Unit>()
  var message: UInt32 = 0
  var wParam: UIntNative = 0
  var lParam: IntNative = 0
  var time: UInt32 = 0
  var ptX: Int32 = 0
  var ptY: Int32 = 0
}

@C
struct RECT4 {
  var left: Int32 = 0
  var top: Int32 = 0
  var right: Int32 = 0
  var bottom: Int32 = 0
}

@C
struct POINT2 {
  var x: Int32 = 0
  var y: Int32 = 0
}

@C
struct SIZE2 {
  var cx: Int32 = 0
  var cy: Int32 = 0
}

@C
struct BLENDFUNCTION {
  var BlendOp: UInt8 = 0
  var BlendFlags: UInt8 = 0
  var SourceConstantAlpha: UInt8 = 0
  var AlphaFormat: UInt8 = 0
}

@C
struct BITMAPINFOHEADER {
  var biSize: UInt32 = 0
  var biWidth: Int32 = 0
  var biHeight: Int32 = 0
  var biPlanes: UInt16 = 0
  var biBitCount: UInt16 = 0
  var biCompression: UInt32 = 0
  var biSizeImage: UInt32 = 0
  var biXPelsPerMeter: Int32 = 0
  var biYPelsPerMeter: Int32 = 0
  var biClrUsed: UInt32 = 0
  var biClrImportant: UInt32 = 0
}

@C
struct BITMAPINFO {
  var header: BITMAPINFOHEADER = BITMAPINFOHEADER()
  var colors: UInt32 = 0
}

@C
struct RectF {
  var x: Float32 = 0.0
  var y: Float32 = 0.0
  var w: Float32 = 0.0
  var h: Float32 = 0.0
}

@C
struct GdiplusStartupInput {
  var GdiplusVersion: UInt32 = 1
  var DebugEventCallback: CPointer<Unit> = CPointer<Unit>()
  var SuppressBackgroundThread: Int32 = 0
  var SuppressExternalCodecs: Int32 = 0
}

@C
struct MENUITEMINFO {
  var cbSize: UInt32 = 0
  var fMask: UInt32 = 0
  var fType: UInt32 = 0
  var fState: UInt32 = 0
  var wID: UInt32 = 0
  var hSubMenu: CPointer<Unit> = CPointer<Unit>()
  var hbmpChecked: CPointer<Unit> = CPointer<Unit>()
  var hbmpUnchecked: CPointer<Unit> = CPointer<Unit>()
  var dwItemData: UIntNative = 0
  var dwTypeData: CPointer<UInt16> = CPointer<UInt16>()
  var cch: UInt32 = 0
  var hbmpItem: CPointer<Unit> = CPointer<Unit>()
}

/* ==================== Win32 FFI ==================== */

foreign {
  func GetModuleHandleW(n: CPointer<UInt16>): CPointer<Unit>
  func GetModuleFileNameW(h: CPointer<Unit>, buf: CPointer<UInt16>, n: UInt32): UInt32
  func GetDpiForSystem(): UInt32
  func GetLastError(): UInt32
  func RegisterClassExW(wc: CPointer<WNDCLASSEXW>): UInt16
  func CreateWindowExW(ex: UInt32, cls: CPointer<UInt16>, title: CPointer<UInt16>, style: UInt32, x: Int32, y: Int32, w: Int32, h: Int32, parent: CPointer<Unit>, menu: CPointer<Unit>, inst: CPointer<Unit>, param: CPointer<Unit>): CPointer<Unit>
  func DestroyWindow(h: CPointer<Unit>): Int32
  func DefWindowProcW(h: CPointer<Unit>, m: UInt32, w: UIntNative, l: IntNative): IntNative
  func GetMessageW(msg: CPointer<MSG>, hwnd: CPointer<Unit>, min: UInt32, max: UInt32): Int32
  func TranslateMessage(msg: CPointer<MSG>): Int32
  func DispatchMessageW(msg: CPointer<MSG>): IntNative
  func PostQuitMessage(code: Int32): Unit
  func GetLocalTime(t: CPointer<Unit>): Unit
  func PostMessageW(h: CPointer<Unit>, m: UInt32, w: UIntNative, l: IntNative): Int32
  func SendMessageW(h: CPointer<Unit>, m: UInt32, w: UIntNative, l: IntNative): IntNative
  func ShowWindow(h: CPointer<Unit>, cmd: Int32): Int32
  func SetForegroundWindow(h: CPointer<Unit>): Int32
  func SetFocus(h: CPointer<Unit>): CPointer<Unit>
  func SetActiveWindow(h: CPointer<Unit>): CPointer<Unit>
  func SetWindowPos(h: CPointer<Unit>, after: IntNative, x: Int32, y: Int32, cx: Int32, cy: Int32, flags: UInt32): Int32
  func GetWindowRect(h: CPointer<Unit>, r: CPointer<RECT4>): Int32
  func GetClientRect(h: CPointer<Unit>, r: CPointer<RECT4>): Int32
  func MoveWindow(hwnd: CPointer<Unit>, x: Int32, y: Int32, w: Int32, hgt: Int32, repaint: Int32): Int32
  func SetCapture(h: CPointer<Unit>): CPointer<Unit>
  func ReleaseCapture(): Int32
  func GetCapture(): CPointer<Unit>
  func GetCursorPos(p: CPointer<POINT2>): Int32
  func SetCursor(c: CPointer<Unit>): CPointer<Unit>
  func LoadCursorW(inst: CPointer<Unit>, name: UIntNative): CPointer<Unit>
  func LoadIconW(inst: CPointer<Unit>, name: UIntNative): CPointer<Unit>
  func CopyIcon(icon: CPointer<Unit>): CPointer<Unit>
  func DestroyIcon(i: CPointer<Unit>): Int32
  func DrawIconEx(dc: CPointer<Unit>, x: Int32, y: Int32, icon: CPointer<Unit>, w: Int32, h: Int32, step: UInt32, brush: CPointer<Unit>, flags: UInt32): Int32
  func GetKeyState(vk: Int32): Int16
  func keybd_event(bVk: UInt8, bScan: UInt8, dwFlags: UInt32, dwExtraInfo: UIntNative): Unit
  func WideCharToMultiByte(cp: UInt32, flags: UInt32, src: CPointer<UInt16>, n: Int32, dst: CPointer<UInt8>, dstN: Int32, def: CPointer<UInt8>, used: CPointer<Int32>): Int32
  func InvalidateRect(h: CPointer<Unit>, r: CPointer<RECT4>, erase: Int32): Int32
  func UpdateWindow(h: CPointer<Unit>): Int32
  func EnableWindow(h: CPointer<Unit>, enable: Int32): Int32
  func IsWindow(h: CPointer<Unit>): Int32
  func GetDC(h: CPointer<Unit>): CPointer<Unit>
  func ReleaseDC(h: CPointer<Unit>, dc: CPointer<Unit>): Int32
  func BeginPaint(h: CPointer<Unit>, ps: CPointer<Unit>): CPointer<Unit>
  func EndPaint(h: CPointer<Unit>, ps: CPointer<Unit>): Int32
  func GetSystemMetrics(idx: Int32): Int32
  func SystemParametersInfoW(action: UInt32, param: UInt32, data: CPointer<Unit>, winIni: UInt32): Int32
  func SetProcessDpiAwarenessContext(ctx: IntNative): Int32
  func GetDpiForWindow(h: CPointer<Unit>): UInt32
  func SetTimer(h: CPointer<Unit>, id: UIntNative, ms: UInt32, proc: CPointer<Unit>): UIntNative
  func KillTimer(h: CPointer<Unit>, id: UIntNative): Int32
  func RegisterHotKey(h: CPointer<Unit>, id: Int32, mods: UInt32, vk: UInt32): Int32
  func UnregisterHotKey(h: CPointer<Unit>, id: Int32): Int32
  func CreatePopupMenu(): CPointer<Unit>
  func DestroyMenu(m: CPointer<Unit>): Int32
  func AppendMenuW(m: CPointer<Unit>, flags: UInt32, item: UIntNative, text: CPointer<UInt16>): Int32
  func InsertMenuItemW(m: CPointer<Unit>, item: UInt32, byPos: Int32, mi: CPointer<MENUITEMINFO>): Int32
  func SetPropW(h: CPointer<Unit>, name: CPointer<UInt16>, data: UIntNative): Int32
  func GetPropW(h: CPointer<Unit>, name: CPointer<UInt16>): UIntNative
  func TrackPopupMenuEx(m: CPointer<Unit>, flags: UInt32, x: Int32, y: Int32, hwnd: CPointer<Unit>, tpm: CPointer<Unit>): Int32
  func MessageBoxW(h: CPointer<Unit>, text: CPointer<UInt16>, caption: CPointer<UInt16>, flags: UInt32): Int32
  func CreateMutexW(attr: CPointer<Unit>, owner: Int32, name: CPointer<UInt16>): CPointer<Unit>
  func CreateFileW(path: CPointer<UInt16>, access: UInt32, share: UInt32, sec: CPointer<Unit>, disp: UInt32, flags: UInt32, templ: CPointer<Unit>): CPointer<Unit>
  func WriteFile(h: CPointer<Unit>, buf: CPointer<UInt8>, n: UInt32, written: CPointer<UInt32>, ov: CPointer<Unit>): Int32
  func ReadFile(h: CPointer<Unit>, buf: CPointer<UInt8>, n: UInt32, read: CPointer<UInt32>, ov: CPointer<Unit>): Int32
  func GetFileSize(h: CPointer<Unit>, high: CPointer<UInt32>): UInt32
  func CloseHandle(h: CPointer<Unit>): Int32
  func Sleep(ms: UInt32): Unit
}

/* ==================== GDI / GDI+ FFI ==================== */

foreign {
  func CreateCompatibleDC(dc: CPointer<Unit>): CPointer<Unit>
  func CreateDIBSection(dc: CPointer<Unit>, bi: CPointer<BITMAPINFO>, usage: UInt32, bits: CPointer<CPointer<Unit>>, section: CPointer<Unit>, offset: UInt32): CPointer<Unit>
  func SelectObject(dc: CPointer<Unit>, obj: CPointer<Unit>): CPointer<Unit>
  func SaveDC(dc: CPointer<Unit>): Int32
  func RestoreDC(dc: CPointer<Unit>, saved: Int32): Int32
  func IntersectClipRect(dc: CPointer<Unit>, l: Int32, t: Int32, r: Int32, b: Int32): Int32
  func DeleteObject(obj: CPointer<Unit>): Int32
  func DeleteDC(dc: CPointer<Unit>): Int32
  func UpdateLayeredWindow(hwnd: CPointer<Unit>, dst: CPointer<Unit>, ptDst: CPointer<POINT2>, size: CPointer<SIZE2>, src: CPointer<Unit>, ptSrc: CPointer<POINT2>, color: UInt32, blend: CPointer<BLENDFUNCTION>, flags: UInt32): Int32
  func CreateSolidBrush(color: UInt32): CPointer<Unit>
  func GetStockObject(idx: Int32): CPointer<Unit>
  func SetTextColor(dc: CPointer<Unit>, c: UInt32): UInt32
  func SetBkColor(dc: CPointer<Unit>, c: UInt32): UInt32
  func SetBkMode(dc: CPointer<Unit>, mode: Int32): Int32
  func GdiplusStartup(token: CPointer<UIntNative>, input: CPointer<GdiplusStartupInput>, output: CPointer<Unit>): Int32
  func GdipCreateFromHDC(dc: CPointer<Unit>, g: CPointer<CPointer<Unit>>): Int32
  func GdipDeleteGraphics(g: CPointer<Unit>): Int32
  func GdipSetSmoothingMode(g: CPointer<Unit>, mode: Int32): Int32
  func GdipSetTextRenderingHint(g: CPointer<Unit>, hint: Int32): Int32
  func GdipSetInterpolationMode(g: CPointer<Unit>, mode: Int32): Int32
  func GdipScaleWorldTransform(g: CPointer<Unit>, sx: Float32, sy: Float32, order: Int32): Int32
  func GdipResetWorldTransform(g: CPointer<Unit>): Int32
  func GdipSetClipRect(g: CPointer<Unit>, x: Float32, y: Float32, w: Float32, h: Float32, mode: Int32): Int32
  func GdipResetClip(g: CPointer<Unit>): Int32
  func GdipCreateSolidFill(color: UInt32, brush: CPointer<CPointer<Unit>>): Int32
  func GdipDeleteBrush(b: CPointer<Unit>): Int32
  func GdipCreatePen1(color: UInt32, width: Float32, unit: Int32, pen: CPointer<CPointer<Unit>>): Int32
  func GdipDeletePen(p: CPointer<Unit>): Int32
  func GdipCreatePath(fillMode: Int32, path: CPointer<CPointer<Unit>>): Int32
  func GdipDeletePath(p: CPointer<Unit>): Int32
  func GdipAddPathArc(p: CPointer<Unit>, x: Float32, y: Float32, w: Float32, h: Float32, start: Float32, sweep: Float32): Int32
  func GdipAddPathLine(p: CPointer<Unit>, x1: Float32, y1: Float32, x2: Float32, y2: Float32): Int32
  func GdipClosePathFigure(p: CPointer<Unit>): Int32
  func GdipFillPath(g: CPointer<Unit>, brush: CPointer<Unit>, path: CPointer<Unit>): Int32
  func GdipDrawPath(g: CPointer<Unit>, pen: CPointer<Unit>, path: CPointer<Unit>): Int32
  func GdipCreateFontFamilyFromName(name: CPointer<UInt16>, collection: CPointer<Unit>, family: CPointer<CPointer<Unit>>): Int32
  func GdipDeleteFontFamily(f: CPointer<Unit>): Int32
  func GdipCreateFont(family: CPointer<Unit>, emSize: Float32, style: Int32, unit: Int32, font: CPointer<CPointer<Unit>>): Int32
  func GdipDeleteFont(f: CPointer<Unit>): Int32
  func GdipDrawString(g: CPointer<Unit>, s: CPointer<UInt16>, len: Int32, font: CPointer<Unit>, rect: CPointer<RectF>, fmt: CPointer<Unit>, brush: CPointer<Unit>): Int32
  func GdipMeasureString(g: CPointer<Unit>, s: CPointer<UInt16>, len: Int32, font: CPointer<Unit>, rect: CPointer<RectF>, fmt: CPointer<Unit>, bounds: CPointer<RectF>, fitted: CPointer<Int32>, lines: CPointer<Int32>): Int32
  func GdipCreateStringFormat(flags: Int32, lang: UInt16, fmt: CPointer<CPointer<Unit>>): Int32
  func GdipDeleteStringFormat(f: CPointer<Unit>): Int32
  func GdipSetStringFormatAlign(f: CPointer<Unit>, align: Int32): Int32
  func GdipSetStringFormatLineAlign(f: CPointer<Unit>, align: Int32): Int32
  func GdipSetStringFormatTrimming(f: CPointer<Unit>, trimming: Int32): Int32
  func GdipSetStringFormatFlags(f: CPointer<Unit>, flags: Int32): Int32
  func GdipCreateBitmapFromFile(name: CPointer<UInt16>, image: CPointer<CPointer<Unit>>): Int32
  func GdipLoadImageFromFile(name: CPointer<UInt16>, image: CPointer<CPointer<Unit>>): Int32
  func GdipGetImageWidth(img: CPointer<Unit>, w: CPointer<UInt32>): Int32
  func GdipGetImageHeight(img: CPointer<Unit>, h: CPointer<UInt32>): Int32
  func GdipDrawImageRectI(g: CPointer<Unit>, img: CPointer<Unit>, x: Int32, y: Int32, w: Int32, h: Int32): Int32
  func GdipDrawImageRectRectI(g: CPointer<Unit>, img: CPointer<Unit>, x: Int32, y: Int32, w: Int32, h: Int32, sx: Int32, sy: Int32, sw: Int32, sh: Int32, unit: Int32, attrs: CPointer<Unit>, cb: CPointer<Unit>, data: CPointer<Unit>): Int32
  func GdipCreateImageAttributes(attrs: CPointer<CPointer<Unit>>): Int32
  func GdipSetImageAttributesColorMatrix(attrs: CPointer<Unit>, typ: Int32, enable: Int32, matrix: CPointer<Float32>, gray: CPointer<Unit>, flags: Int32): Int32
  func GdipDisposeImageAttributes(attrs: CPointer<Unit>): Int32
  func GdipSetClipPath(g: CPointer<Unit>, path: CPointer<Unit>, combine: Int32): Int32
  func GdipGetImageThumbnail(img: CPointer<Unit>, tw: Int32, th: Int32, thumb: CPointer<CPointer<Unit>>, cb: CPointer<Unit>, data: CPointer<Unit>): Int32
  func GdipCreateHBITMAPFromBitmap(bmp: CPointer<Unit>, hbm: CPointer<CPointer<Unit>>, bg: UInt32): Int32
  func GdipDisposeImage(img: CPointer<Unit>): Int32
}

/* ==================== Shell / 注册表 / 文件 FFI ==================== */

foreign {
  func GetWindowTextW(h: CPointer<Unit>, buf: CPointer<UInt16>, n: Int32): Int32
  func SetWindowTextW(h: CPointer<Unit>, text: CPointer<UInt16>): Int32
  func SetWindowLongPtrW(h: CPointer<Unit>, idx: Int32, v: CPointer<Unit>): CPointer<Unit>
  func GetWindowLongPtrW(h: CPointer<Unit>, idx: Int32): CPointer<Unit>
  func CallWindowProcW(proc: CPointer<Unit>, h: CPointer<Unit>, m: UInt32, w: UIntNative, l: IntNative): IntNative
  func FillRect(dc: CPointer<Unit>, r: CPointer<RECT4>, brush: CPointer<Unit>): Int32
  func GetOpenFileNameW(ofn: CPointer<UInt8>): Int32
  func ShellExecuteW(h: CPointer<Unit>, op: CPointer<UInt16>, file: CPointer<UInt16>, params: CPointer<UInt16>, dir: CPointer<UInt16>, show: Int32): CPointer<Unit>
  func ShellExecuteExW(info: CPointer<UInt8>): Int32
  func Shell_NotifyIconW(msg: UInt32, data: CPointer<UInt8>): Int32
  func CreateBitmap(w: Int32, h: Int32, planes: UInt32, bitsPerPixel: UInt32, bits: CPointer<UInt8>): CPointer<Unit>
  func CreateIconIndirect(info: CPointer<UInt8>): CPointer<Unit>
  func RegisterWindowMessageW(name: CPointer<UInt16>): UInt32
  func SHGetFolderPathW(h: CPointer<Unit>, csidl: Int32, token: CPointer<Unit>, flags: UInt32, path: CPointer<UInt16>): Int32
  func SHFileOperationW(op: CPointer<UInt8>): Int32
  func SHBrowseForFolderW(bi: CPointer<UInt8>): CPointer<Unit>
  func SHGetPathFromIDListW(pidl: CPointer<Unit>, buf: CPointer<UInt16>): Int32
  func SHGetFileInfoW(path: CPointer<UInt16>, attrs: UInt32, info: CPointer<UInt8>, size: UInt32, flags: UInt32): UIntNative
  func ExtractIconExW(file: CPointer<UInt16>, index: Int32, large: CPointer<CPointer<Unit>>, small: CPointer<CPointer<Unit>>, count: UInt32): UInt32
  func CoTaskMemFree(p: CPointer<Unit>): Unit
  func DragAcceptFiles(h: CPointer<Unit>, accept: Int32): Unit
  func DragQueryFileW(drop: UIntNative, index: UInt32, buf: CPointer<UInt16>, len: UInt32): UInt32
  func DragFinish(drop: UIntNative): Unit
  func GetFileAttributesW(path: CPointer<UInt16>): UInt32
  func MoveFileW(from: CPointer<UInt16>, to: CPointer<UInt16>): Int32
  func CopyFileW(from: CPointer<UInt16>, to: CPointer<UInt16>, failIfExists: Int32): Int32
  func DeleteFileW(path: CPointer<UInt16>): Int32
  func CreateDirectoryW(path: CPointer<UInt16>, sec: CPointer<Unit>): Int32
  func RemoveDirectoryW(path: CPointer<UInt16>): Int32
  func FindFirstFileW(pattern: CPointer<UInt16>, data: CPointer<UInt8>): CPointer<Unit>
  func FindNextFileW(handle: CPointer<Unit>, data: CPointer<UInt8>): Int32
  func FindClose(handle: CPointer<Unit>): Int32
  func RegOpenKeyExW(root: IntNative, sub: CPointer<UInt16>, opts: UInt32, sam: UInt32, out: CPointer<CPointer<Unit>>): Int32
  func RegCreateKeyExW(root: IntNative, sub: CPointer<UInt16>, reserved: UInt32, cls: CPointer<UInt16>, opts: UInt32, sam: UInt32, sec: CPointer<Unit>, out: CPointer<CPointer<Unit>>, disp: CPointer<UInt32>): Int32
  func RegSetValueExW(key: CPointer<Unit>, name: CPointer<UInt16>, reserved: UInt32, kind: UInt32, data: CPointer<UInt8>, cb: UInt32): Int32
  func RegQueryValueExW(key: CPointer<Unit>, name: CPointer<UInt16>, reserved: CPointer<UInt32>, kind: CPointer<UInt32>, data: CPointer<UInt8>, cb: CPointer<UInt32>): Int32
  func RegDeleteValueW(key: CPointer<Unit>, name: CPointer<UInt16>): Int32
  func RegCloseKey(key: CPointer<Unit>): Int32
}

/* ==================== SQLite FFI ==================== */

foreign {
  func sqlite3_open(filename: CPointer<UInt8>, db: CPointer<CPointer<Unit>>): Int32
  func sqlite3_close(db: CPointer<Unit>): Int32
  func sqlite3_exec(db: CPointer<Unit>, sql: CPointer<UInt8>, cb: CPointer<Unit>, arg: CPointer<Unit>, err: CPointer<CPointer<UInt8>>): Int32
  func sqlite3_prepare_v2(db: CPointer<Unit>, sql: CPointer<UInt8>, n: Int32, stmt: CPointer<CPointer<Unit>>, tail: CPointer<CPointer<UInt8>>): Int32
  func sqlite3_step(stmt: CPointer<Unit>): Int32
  func sqlite3_finalize(stmt: CPointer<Unit>): Int32
  func sqlite3_column_int64(stmt: CPointer<Unit>, col: Int32): Int64
  func sqlite3_column_text(stmt: CPointer<Unit>, col: Int32): CPointer<UInt8>
  func sqlite3_column_type(stmt: CPointer<Unit>, col: Int32): Int32
  func sqlite3_bind_text(stmt: CPointer<Unit>, idx: Int32, text: CPointer<UInt8>, n: Int32, destructor: IntNative): Int32
  func sqlite3_bind_int64(stmt: CPointer<Unit>, idx: Int32, v: Int64): Int32
  func sqlite3_bind_null(stmt: CPointer<Unit>, idx: Int32): Int32
  func sqlite3_last_insert_rowid(db: CPointer<Unit>): Int64
  func sqlite3_errmsg(db: CPointer<Unit>): CPointer<UInt8>
}

/* ==================== 输入法 / 剪贴板 FFI ==================== */

foreign {
  func GetTickCount(): UInt32
  func OpenClipboard(h: CPointer<Unit>): Int32
  func CloseClipboard(): Int32
  func GetClipboardData(format: UInt32): CPointer<Unit>
  func GlobalLock(h: CPointer<Unit>): CPointer<Unit>
  func GlobalUnlock(h: CPointer<Unit>): Int32
  func IsClipboardFormatAvailable(format: UInt32): Int32
  func AddClipboardFormatListener(hwnd: CPointer<Unit>): Int32
  func RemoveClipboardFormatListener(hwnd: CPointer<Unit>): Int32
  func RegisterClipboardFormatW(name: CPointer<UInt16>): UInt32
  func EmptyClipboard(): Int32
  func SetClipboardData(format: UInt32, mem: CPointer<Unit>): CPointer<Unit>
  func GlobalAlloc(flags: UInt32, bytes: UIntNative): CPointer<Unit>
  func GlobalFree(mem: CPointer<Unit>): CPointer<Unit>
  func GlobalSize(mem: CPointer<Unit>): UIntNative
  func GetForegroundWindow(): CPointer<Unit>
  func ImmGetContext(h: CPointer<Unit>): CPointer<Unit>
  func ImmReleaseContext(h: CPointer<Unit>, himc: CPointer<Unit>): Int32
  func ImmGetCompositionStringW(himc: CPointer<Unit>, idx: Int32, buf: CPointer<UInt8>, len: Int32): Int32
  func ImmSetCompositionWindow(himc: CPointer<Unit>, form: CPointer<UInt8>): Int32
  func ImmSetCandidateWindow(himc: CPointer<Unit>, form: CPointer<UInt8>): Int32
  func CoInitializeEx(pv: CPointer<Unit>, flags: UInt32): Int32
  func CoUninitialize(): Unit
  func CoCreateInstance(clsid: CPointer<UInt8>, outer: CPointer<Unit>, ctx: UInt32, iid: CPointer<UInt8>, out: CPointer<CPointer<Unit>>): Int32
}

/* ==================== 常量 ==================== */

const WS_POPUP: UInt32 = 0x80000000
const WS_CHILD: UInt32 = 0x40000000
const WS_VISIBLE: UInt32 = 0x10000000
const WS_BORDER: UInt32 = 0x00800000
const WS_TABSTOP: UInt32 = 0x00010000
const WS_CLIPCHILDREN: UInt32 = 0x02000000
const ES_AUTOHSCROLL: UInt32 = 0x80
const ES_PASSWORD: UInt32 = 0x20
const ES_CENTER: UInt32 = 0x1
const WM_CREATE: UInt32 = 0x0001
const WM_DESTROY: UInt32 = 0x0002
const WM_PAINT: UInt32 = 0x000F
const WM_CLOSE: UInt32 = 0x0010
const WM_ERASEBKGND: UInt32 = 0x0014
const WM_CTLCOLOREDIT: UInt32 = 0x0133
const WM_CTLCOLORSTATIC: UInt32 = 0x0138
const WM_ACTIVATE: UInt32 = 0x0006
const WM_SETFONT: UInt32 = 0x0030
const WM_KEYDOWN: UInt32 = 0x0100
const WM_KEYUP: UInt32 = 0x0101
const WM_CHAR: UInt32 = 0x0102
const WM_SYSKEYDOWN: UInt32 = 0x0104
const WM_TIMER: UInt32 = 0x0113
const WM_HOTKEY: UInt32 = 0x0312
const WM_CLIPBOARDUPDATE: UInt32 = 0x031D
const WM_MOUSEMOVE: UInt32 = 0x0200
const WM_LBUTTONDOWN: UInt32 = 0x0201
const WM_LBUTTONUP: UInt32 = 0x0202
const WM_LBUTTONDBLCLK: UInt32 = 0x0203
const WM_RBUTTONUP: UInt32 = 0x0205
const WM_MOUSEWHEEL: UInt32 = 0x020A
const WM_DROPFILES: UInt32 = 0x0233
const WM_NCHITTEST: UInt32 = 0x0084
const WM_SETCURSOR: UInt32 = 0x0020
const WM_GETDLGCODE: UInt32 = 0x0087
const WM_SETTEXT: UInt32 = 0x000C
const WM_GETTEXTLENGTH: UInt32 = 0x000E
const WM_GETTEXT: UInt32 = 0x000D
const WM_APP: UInt32 = 0x8000

const WM_IME_STARTCOMPOSITION: UInt32 = 0x010D
const WM_IME_ENDCOMPOSITION: UInt32 = 0x010E
const WM_IME_COMPOSITION: UInt32 = 0x010F
const GCS_COMPSTR: Int32 = 0x0008
const GCS_RESULTSTR: Int32 = 0x0800
const CFS_POINT: UInt32 = 0x0002
const CFS_CANDIDATEPOS: UInt32 = 0x0040
const CF_UNICODETEXT: UInt32 = 13
const CF_HDROP: UInt32 = 15
const CF_BITMAP: UInt32 = 2
const CF_DIB: UInt32 = 8
const GMEM_MOVEABLE: UInt32 = 0x0002

const EX_LAYERED: UInt32 = 0x00080000
const EX_TOOLWINDOW: UInt32 = 0x00000080
const EX_TOPMOST: UInt32 = 0x00000008
const EX_NOACTIVATE: UInt32 = 0x08000000

const SW_HIDE: Int32 = 0
const SW_SHOWNOACTIVATE: Int32 = 4
const SW_SHOW: Int32 = 5
const SW_SHOWNA: Int32 = 8

const SWP_NOSIZE: UInt32 = 0x0001
const SWP_NOMOVE: UInt32 = 0x0002
const SWP_NOZORDER: UInt32 = 0x0004
const SWP_NOACTIVATE: UInt32 = 0x0010
const SWP_NOOWNERZORDER: UInt32 = 0x0200

const HWND_TOP: IntNative = 0
const HWND_BOTTOM: IntNative = 1
const HWND_TOPMOST: IntNative = -1
const HWND_NOTOPMOST: IntNative = -2

const VK_SHIFT: Int32 = 0x10
const VK_CONTROL: Int32 = 0x11
const VK_MENU: Int32 = 0x12
const VK_ESCAPE: Int32 = 0x1B
const VK_RETURN: Int32 = 0x0D
const VK_BACK: Int32 = 0x08
const VK_TAB: Int32 = 0x09
const VK_SPACE: Int32 = 0x20
const VK_F1: Int32 = 0x70

const IDC_ARROW: UIntNative = 32512
const IDC_HAND: UIntNative = 32649
const IDC_IBEAM: UIntNative = 32513
const IDC_SIZEWE: UIntNative = 32644
const IDC_SIZENS: UIntNative = 32645
const IDC_SIZENWSE: UIntNative = 32642
const IDC_SIZENESW: UIntNative = 32643
const IDC_SIZEALL: UIntNative = 32646
const IDI_APPLICATION: UIntNative = 32512

const MB_OK: UInt32 = 0
const MB_YESNO: UInt32 = 4
const MB_ICONWARNING: UInt32 = 0x30
const MB_ICONQUESTION: UInt32 = 0x20
const MB_ICONERROR: UInt32 = 0x10
const MB_TOPMOST: UInt32 = 0x40000
const IDYES: Int32 = 6
const IDOK: Int32 = 1
const IDCANCEL: Int32 = 2

const INVALID_FILE_ATTRIBUTES: UInt32 = 0xFFFFFFFF
const FILE_ATTRIBUTE_DIRECTORY: UInt32 = 0x10
const FILE_ATTRIBUTE_HIDDEN: UInt32 = 0x2
const FILE_ATTRIBUTE_SYSTEM: UInt32 = 0x4
const CSIDL_DESKTOPDIRECTORY: Int32 = 0x0010

const MF_STRING: UInt32 = 0
const MF_POPUP: UInt32 = 0x00000010
const MF_SEPARATOR: UInt32 = 0x00000800
const MF_CHECKED: UInt32 = 0x00000008
const MF_GRAYED: UInt32 = 0x00000001
const TPM_RETURNCMD: UInt32 = 0x0100
const TPM_RIGHTBUTTON: UInt32 = 0x0002
const TPM_NONOTIFY: UInt32 = 0x0080
const MIIM_STATE: UInt32 = 0x00000001
const MIIM_ID: UInt32 = 0x00000002
const MIIM_SUBMENU: UInt32 = 0x00000004
const MIIM_FTYPE: UInt32 = 0x00000100
const MIIM_STRING: UInt32 = 0x00000040
const MFT_SEPARATOR: UInt32 = 0x00000800
const MFS_CHECKED: UInt32 = 0x00000008
const MFS_GRAYED: UInt32 = 0x00000003

const KEY_SET_VALUE: UInt32 = 0x0002
const KEY_READ: UInt32 = 0x00020019
const REG_SZ: UInt32 = 1

const NIM_ADD: UInt32 = 0
const NIM_MODIFY: UInt32 = 1
const NIM_DELETE: UInt32 = 2
const NIF_MESSAGE: UInt32 = 0x1
const NIF_ICON: UInt32 = 0x2
const NIF_TIP: UInt32 = 0x4
const TRAY_MSG: UInt32 = WM_APP + 1

const MOD_ALT: UInt32 = 1
const MOD_CONTROL: UInt32 = 2
const MOD_SHIFT: UInt32 = 4
const MOD_WIN: UInt32 = 8
const HOTKEY_ID: Int32 = 1

const ULW_ALPHA: UInt32 = 2
const AC_SRC_ALPHA: UInt8 = 1

const FOF_ALLOWUNDO: UInt16 = 0x0040
const FOF_NOERRORUI: UInt16 = 0x0400
const FOF_SILENT: UInt16 = 0x0004
const FO_DELETE: UInt32 = 3

const SEE_MASK_INVOKEIDLIST: UInt32 = 0x0000000C
const SEE_MASK_FLAG_NO_UI: UInt32 = 0x00000400

const SHGFI_ICON: UInt32 = 0x100
const SHGFI_LARGEICON: UInt32 = 0x0
const SHGFI_USEFILEATTRIBUTES: UInt32 = 0x10

/* ==================== 基础工具 ==================== */

var DIAG_ON = false

func toWide(s: String): CPointer<UInt16> {
  let runes = s.toRuneArray()
  let units = ArrayList<UInt16>()
  for (r in runes) {
    let cp = UInt32(r)
    if (cp <= 0xFFFF) {
      units.add(UInt16(cp))
    } else {
      let v = cp - 0x10000
      units.add(UInt16(0xD800 + ((v >> 10) & 0x3FF)))
      units.add(UInt16(0xDC00 + (v & 0x3FF)))
    }
  }
  let p = unsafe { LibC.malloc<UInt16>(count: Int64(units.size + 1)) }
  for (i in 0..units.size) {
    unsafe { p.write(Int64(i), units[i]) }
  }
  unsafe { p.write(Int64(units.size), UInt16(0)) }
  return p
}

func wideLen(p: CPointer<UInt16>): Int64 {
  var i = 0
  while (unsafe { p.read(Int64(i)) } != 0) {
    i++
  }
  return i
}

func fromWide(p: CPointer<UInt16>): String {
  return fromWideAt(p, 0)
}

func fromWideAt(p: CPointer<UInt16>, start: Int64): String {
  let end = wideLenAt(p, start)
  var units = ArrayList<Rune>()
  var i = start
  while (i < end) {
    let u = Int64(unsafe { p.read(Int64(i)) })
    if (u >= 0xD800 && u <= 0xDBFF && i + 1 < end) {
      let v = Int64(unsafe { p.read(Int64(i + 1)) })
      if (v >= 0xDC00 && v <= 0xDFFF) {
        let cp = 0x10000 + ((u - 0xD800) << 10) + (v - 0xDC00)
        units.add(Rune(cp))
        i += 2
        continue
      }
      units.add(Rune(0xFFFD))
    } else if (u >= 0xD800 && u <= 0xDFFF) {
      units.add(Rune(0xFFFD))
    } else {
      units.add(Rune(u))
    }
    i++
  }
  var s = ""
  for (r in units) {
    s += r.toString()
  }
  return s
}

func freeWide(p: CPointer<UInt16>): Unit {
  if (!p.isNull()) {
    unsafe { LibC.free(p) }
  }
}

/** UTF-8 字节缓冲（SQLite / 日志用），调用者负责 LibC.free */
func toUtf8(s: String): CPointer<UInt8> {
  let bytes = s.toArray()
  let p = unsafe { LibC.malloc<UInt8>(count: Int64(bytes.size + 1)) }
  for (i in 0..bytes.size) {
    unsafe { p.write(Int64(i), bytes[i]) }
  }
  unsafe { p.write(Int64(bytes.size), UInt8(0)) }
  return p
}

func fromUtf8(p: CPointer<UInt8>): String {
  if (p.isNull()) {
    return ""
  }
  var i = 0
  let bytes = ArrayList<UInt8>()
  while (true) {
    let b = unsafe { p.read(Int64(i)) }
    if (b == 0) {
      break
    }
    bytes.add(b)
    i++
  }
  let arr = Array<UInt8>(bytes.size, repeat: 0)
  for (j in 0..bytes.size) {
    arr[j] = bytes[j]
  }
  return String.fromUtf8(arr)
}

func envVar(name: String): String {
  match (getVariable(name)) {
    case Some(v) => return v
    case None => return ""
  }
}

func pathJoin(a: String, b: String): String {
  if (a.isEmpty()) {
    return b
  }
  let last = a.toRuneArray()[a.toRuneArray().size - 1]
  if (Int64(UInt32(last)) == 47 || Int64(UInt32(last)) == 92) {
    return a + b
  }
  return a + "\\" + b
}

func lastSep(s: String): Int64 {
  var i = s.toRuneArray().size - 1
  let rs = s.toRuneArray()
  while (i >= 0) {
    if (Int64(UInt32(rs[i])) == 92 || Int64(UInt32(rs[i])) == 47) {
      return i
    }
    i--
  }
  return -1
}

/** 按 rune 下标切片（String 的 s[a..b] 是字节下标，遇到中文会切坏） */
func runesSlice(s: String, from: Int64, to: Int64): String {
  let rs = s.toRuneArray()
  var lo = from
  if (lo < 0) { lo = 0 }
  var hi = to
  if (hi > rs.size) { hi = rs.size }
  var out = ""
  var i = lo
  while (i < hi) {
    out += rs[i].toString()
    i++
  }
  return out
}

func fileNameOf(s: String): String {
  let i = lastSep(s)
  if (i < 0) {
    return s
  }
  return runesSlice(s, i + 1, s.toRuneArray().size)
}

func dirNameOf(s: String): String {
  let i = lastSep(s)
  if (i <= 0) {
    return s
  }
  return runesSlice(s, 0, i)
}

func extOf(s: String): String {
  let name = fileNameOf(s)
  let rs = name.toRuneArray()
  var i = rs.size - 1
  while (i >= 0) {
    if (Int64(UInt32(rs[i])) == 46) {
      if (i == 0) {
        return ""
      }
      return runesSlice(name, i + 1, rs.size)
    }
    i--
  }
  return ""
}

func stemOf(s: String): String {
  let name = fileNameOf(s)
  let ext = extOf(name)
  if (ext.isEmpty()) {
    return name
  }
  return runesSlice(name, 0, name.toRuneArray().size - ext.toRuneArray().size - 1)
}

func lowerAscii(s: String): String {
  let rs = s.toRuneArray()
  var out = ""
  for (r in rs) {
    let c = Int64(UInt32(r))
    if (c >= 65 && c <= 90) {
      out += Rune(c + 32).toString()
    } else {
      out += r.toString()
    }
  }
  return out
}

func sameText(a: String, b: String): Bool {
  return lowerAscii(a) == lowerAscii(b)
}

/* GB2312 汉字按拼音排序的首字母区间（GBK 双字节码），用于快捷搜索的拼音首字母 */
let PY_LETTERS: String = "abcdefghjklmnopqrstwxyz"
let PY_START: Array<Int32> = [0xB0A1, 0xB0C5, 0xB2C1, 0xB4EE, 0xB6EA, 0xB7A2, 0xB8C1, 0xB9FE, 0xBBF7, 0xBFA6, 0xC0AC, 0xC2E8, 0xC4C3, 0xC5B6, 0xC5BE, 0xC6DA, 0xC8BB, 0xC8F6, 0xCBFA, 0xCDDA, 0xCEF4, 0xD1B9, 0xD4D1]
let PY_END: Array<Int32> = [0xB0C4, 0xB2C0, 0xB4ED, 0xB6E9, 0xB7A1, 0xB8C0, 0xB9FD, 0xBBF6, 0xBFA5, 0xC0AB, 0xC2E7, 0xC4C2, 0xC5B5, 0xC5BD, 0xC6D9, 0xC8BA, 0xC8F5, 0xCBF9, 0xCDD9, 0xCEF3, 0xD1B8, 0xD4D0, 0xD7F9]

func gbkPyInitial(code: Int32): String {
  let letters = PY_LETTERS.toRuneArray()
  var i: Int64 = 0
  while (i < PY_START.size) {
    if (code >= PY_START[i] && code <= PY_END[i]) {
      return letters[i].toString()
    }
    i++
  }
  return ""
}

/** 提取拼音首字母与拉丁字母/数字（小写），其余字符跳过 */
func pinyinInitials(text: String): String {
  let w = toWide(text)
  let units = wideLen(w)
  if (units <= 0) {
    freeWide(w)
    return ""
  }
  let cap = units * 2 + 2
  let dst = unsafe { LibC.malloc<UInt8>(count: cap) }
  let got = Int64(unsafe { WideCharToMultiByte(936, 0, w, Int32(units), dst, Int32(cap), CPointer<UInt8>(), CPointer<Int32>()) })
  freeWide(w)
  if (got <= 0) {
    unsafe { LibC.free(dst) }
    return ""
  }
  var out = ""
  var i: Int64 = 0
  while (i < got) {
    let b = Int64(unsafe { dst.read(i) })
    if (b < 0x80) {
      if ((b >= 0x30 && b <= 0x39) || (b >= 0x61 && b <= 0x7A)) {
        out += Rune(UInt32(b)).toString()
      } else if (b >= 0x41 && b <= 0x5A) {
        out += Rune(UInt32(b + 32)).toString()
      }
      i++
    } else if (i + 1 < got) {
      let b2 = Int64(unsafe { dst.read(i + 1) })
      out += gbkPyInitial(Int32((b << 8) | b2))
      i += 2
    } else {
      i++
    }
  }
  unsafe { LibC.free(dst) }
  return out
}

/* ==================== 文件系统 ==================== */

func fileAttrs(path: String): UInt32 {
  let w = toWide(path)
  let a = unsafe { GetFileAttributesW(w) }
  freeWide(w)
  return a
}

func pathExists(path: String): Bool {
  return fileAttrs(path) != INVALID_FILE_ATTRIBUTES
}

func isDirPath(path: String): Bool {
  let a = fileAttrs(path)
  return a != INVALID_FILE_ATTRIBUTES && (a & FILE_ATTRIBUTE_DIRECTORY) != 0
}

func isFileHidden(path: String): Bool {
  let a = fileAttrs(path)
  if (a == INVALID_FILE_ATTRIBUTES) {
    return true
  }
  return (a & (FILE_ATTRIBUTE_HIDDEN | FILE_ATTRIBUTE_SYSTEM)) != 0
}

func ensureDir(path: String): Unit {
  if (!isDirPath(path)) {
    let w = toWide(path)
    unsafe { CreateDirectoryW(w, CPointer<Unit>()) }
    freeWide(w)
  }
}

class FileItem {
  var name: String = ""
  var isDir: Bool = false
  var hidden: Bool = false
}

func listDirectory(path: String): ArrayList<FileItem> {
  let result = ArrayList<FileItem>()
  let pattern = toWide(pathJoin(path, "*"))
  let buf = unsafe { LibC.malloc<UInt8>(count: 1024) }
  let h = unsafe { FindFirstFileW(pattern, buf) }
  freeWide(pattern)
  if (h.isNull()) {
    unsafe { LibC.free(buf) }
    return result
  }
  var ok = true
  while (ok) {
    let attr = unsafe { CPointer<UInt32>(buf).read(0) }
    let namePtr = unsafe { CPointer<UInt16>(buf) }
    let name = fromWideAt(CPointer<UInt16>(buf), 22)
    // cFileName 偏移 44 字节 = UInt16 索引 22
    if (name != "." && name != "..") {
      let it = FileItem()
      it.name = name
      it.isDir = (attr & FILE_ATTRIBUTE_DIRECTORY) != 0
      it.hidden = (attr & (FILE_ATTRIBUTE_HIDDEN | FILE_ATTRIBUTE_SYSTEM)) != 0
      result.add(it)
    }
    ok = unsafe { FindNextFileW(h, buf) } != 0
  }
  unsafe { FindClose(h) }
  unsafe { LibC.free(buf) }
  return result
}

func copyTree(src: String, dst: String): Bool {
  if (isDirPath(src)) {
    ensureDir(dst)
    for (it in listDirectory(src)) {
      copyTree(pathJoin(src, it.name), pathJoin(dst, it.name))
    }
    return true
  }
  let a = toWide(src)
  let b = toWide(dst)
  let ok = unsafe { CopyFileW(a, b, 0) } != 0
  freeWide(a)
  freeWide(b)
  return ok
}

func deleteTree(path: String): Unit {
  if (isDirPath(path)) {
    for (it in listDirectory(path)) {
      deleteTree(pathJoin(path, it.name))
    }
    let w = toWide(path)
    unsafe { RemoveDirectoryW(w) }
    freeWide(w)
  } else {
    let w = toWide(path)
    unsafe { DeleteFileW(w) }
    freeWide(w)
  }
}

/** 移动文件/目录；跨盘失败时退化为复制+删除 */
func movePath(src: String, dst: String): Bool {
  let a = toWide(src)
  let b = toWide(dst)
  let ok = unsafe { MoveFileW(a, b) } != 0
  freeWide(a)
  freeWide(b)
  if (ok) {
    return true
  }
  if (copyTree(src, dst)) {
    deleteTree(src)
    return true
  }
  return false
}

func uniqueName(dir: String, name: String): String {
  if (!pathExists(pathJoin(dir, name))) {
    return name
  }
  let stem = stemOf(name)
  let ext = extOf(name)
  // 与 JavaFX 版一致：同名序号从 2 开始（xxx (2).md）
  var i = 2
  while (true) {
    let candidate = if (ext.isEmpty()) { stem + " (" + i.toString() + ")" } else { stem + " (" + i.toString() + ")." + ext }
    if (!pathExists(pathJoin(dir, candidate))) {
      return candidate
    }
    i++
  }
  return name
}

func desktopDir(): String {
  let buf = unsafe { LibC.malloc<UInt16>(count: 260) }
  unsafe { SHGetFolderPathW(CPointer<Unit>(), CSIDL_DESKTOPDIRECTORY, CPointer<Unit>(), 0, buf) }
  let d = fromWide(buf)
  unsafe { LibC.free(buf) }
  return d
}

func workArea(): RECT4 {
  var r = RECT4()
  unsafe { SystemParametersInfoW(0x0030, 0, CPointer<Unit>(CPointer<UInt8>(inout r)), 0) }
  return r
}

/* ==================== 日志 ==================== */

var LOG_FILE: String = ""
var LOG_HANDLE: CPointer<Unit> = CPointer<Unit>()

func initLog(file: String): Unit {
  LOG_FILE = file
}

func logLine(msg: String): Unit {
  if (LOG_HANDLE.isNull() && !LOG_FILE.isEmpty()) {
    let w = toWide(LOG_FILE)
    LOG_HANDLE = unsafe { CreateFileW(w, 0x4, 0x1, CPointer<Unit>(), 4, 0x80, CPointer<Unit>()) }
    freeWide(w)
  }
  if (LOG_HANDLE.isNull()) {
    return
  }
  let line = msg + "\r\n"
  let p = toUtf8(line)
  var written: UInt32 = 0
  unsafe { WriteFile(LOG_HANDLE, p, UInt32(line.toArray().size), inout written, CPointer<Unit>()) }
  unsafe { LibC.free(p) }
}
func wideLenAt(p: CPointer<UInt16>, start: Int64): Int64 {
  var i = start
  while (unsafe { p.read(Int64(i)) } != 0) {
    i++
  }
  return i
}

func pad2(v: Int64): String {
  return if (v < 10) { "0" + v.toString() } else { v.toString() }
}

/** 本机当前时间 "YYYY-MM-DD HH:MM:SS"；winsqlite3 的 datetime('now','localtime') 不可靠，自己取 */
func nowLocalText(): String {
  let buf = zeroBuf(16)
  unsafe { GetLocalTime(CPointer<Unit>(buf)) }
  let u = CPointer<UInt16>(buf)
  let y = Int64(unsafe { u.read(0) })
  let mo = Int64(unsafe { u.read(1) })
  let d = Int64(unsafe { u.read(3) })
  let hh = Int64(unsafe { u.read(4) })
  let mi = Int64(unsafe { u.read(5) })
  let ss = Int64(unsafe { u.read(6) })
  freeBuf(buf)
  return "${y}-${pad2(mo)}-${pad2(d)} ${pad2(hh)}:${pad2(mi)}:${pad2(ss)}"
}
