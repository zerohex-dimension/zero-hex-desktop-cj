package zhex

import std.collection.*
import std.math.*

/* ==================== 颜色（Win11 深色） ==================== */

func rgb(r: Int32, g: Int32, b: Int32): UInt32 {
  return UInt32(0xFF000000) | UInt32(r << 16) | UInt32(g << 8) | UInt32(b)
}

func argb(a: Int32, color: UInt32): UInt32 {
  return (UInt32(a) << 24) | (color & 0x00FFFFFF)
}

/* 主题色：窗体底色取主题色的浅调（如红→粉），标题栏取主题色的深调（如红→深红），
   浅底上文字统一改为深色以保证清晰可辨 */
let THEME_NAMES: Array<String> = ["black", "white", "red", "blue", "green", "purple"]
let THEME_LABELS: Array<String> = ["黑色", "白色", "红色", "蓝色", "绿色", "紫色"]

var THEME_NAME: String = "black"
var THEME_BG_RGB: UInt32 = 0xA0A0A0
var THEME_TITLE_RGB: UInt32 = 0x242424

var C_WIN_BG: UInt32 = 0xFFA0A0A0
var C_TITLE_BG: UInt32 = 0xFF242424
var C_TITLE_TEXT: UInt32 = 0xFFF5F5F5
var C_TITLE_ICON: UInt32 = 0xB8FFFFFF
var C_TITLE_HOVER: UInt32 = 0x2EFFFFFF
var C_ACCENT: UInt32 = 0xFF3A3A3A
/* 强调文字色：彩色主题取主题色本身，黑白主题取负色（深色正文），
   保证任何主题下强调文字都与主题同源，不出现无关的蓝色 */
var C_ACCENT_TEXT: UInt32 = 0xFF121212
var C_ACCENT_HOVER: UInt32 = 0xFF121212
var C_ACCENT_INK: UInt32 = 0xFFFFFFFF
var C_ACCENT_FILL: UInt32 = 0xFF3A3A3A
var C_ACCENT_FILL_HOVER: UInt32 = 0xFF4A4A4A
var C_ACCENT_SOFT: UInt32 = 0x1F000000
var C_TEXT: UInt32 = 0xFF121212
var C_TEXT2: UInt32 = 0xFF3A3A3A
var C_TEXT3: UInt32 = 0xFF575757
var C_CARD: UInt32 = 0x40FFFFFF
var C_CARD_HOVER: UInt32 = 0x66FFFFFF
var C_STROKE: UInt32 = 0x2E000000
var C_INPUT: UInt32 = 0x1F000000
var C_INPUT_HOVER: UInt32 = 0x2B000000
var C_DANGER: UInt32 = 0xFFB3261E
var C_DANGER_HOVER: UInt32 = 0x1FB3261E
var C_FLYOUT: UInt32 = 0xFFF7F7F9
var C_FLYOUT_STROKE: UInt32 = 0x2E000000
var C_TRACK: UInt32 = 0x33000000
var C_HAIRLINE: UInt32 = 0x1F000000
var C_HAIRLINE_SOFT: UInt32 = 0x12000000
var C_OUTLINE: UInt32 = 0x3D000000
var C_WIN_STROKE: UInt32 = 0x33000000
var C_CHIP_OUTLINE: UInt32 = 0x4D000000
var C_HOVER_SOFT: UInt32 = 0x1F000000
var C_BTN_OFF_STROKE: UInt32 = 0x14000000
var C_SCROLL_THUMB: UInt32 = 0x40000000

/** 主题名归一；未知名称回落到黑色 */
func themeKey(name: String): String {
  let n = lowerAscii(name.trimAscii())
  for (t in THEME_NAMES) {
    if (t == n) {
      return n
    }
  }
  return "black"
}

/** 主题色块（设置页色板用），取该主题标题栏的深色调填色 */
func themeSwatch(name: String): UInt32 {
  let n = themeKey(name)
  if (n == "white") {
    return 0xFFF3F3F5
  }
  if (n == "red") {
    return 0xFFCB4253
  }
  if (n == "blue") {
    return 0xFF4479B8
  }
  if (n == "green") {
    return 0xFF46925F
  }
  if (n == "purple") {
    return 0xFF7B5CBB
  }
  return 0xFF2C2C2C
}

/** 切换主题：窗体底色取主题色浅调，标题栏取主题色深调，浅底上文字改用深色 */
func setTheme(name: String): Unit {
  let n = themeKey(name)
  THEME_NAME = n
  // 浅色底通用叠加色；白色主题在下方单独改回深色叠加
  C_CARD = 0x40FFFFFF
  C_CARD_HOVER = 0x66FFFFFF
  C_STROKE = 0x2E000000
  C_INPUT = 0x1F000000
  C_INPUT_HOVER = 0x2B000000
  C_FLYOUT = 0xFFF7F7F9
  C_FLYOUT_STROKE = 0x2E000000
  C_TRACK = 0x33000000
  C_HAIRLINE = 0x1F000000
  C_HAIRLINE_SOFT = 0x12000000
  C_OUTLINE = 0x3D000000
  C_WIN_STROKE = 0x33000000
  C_CHIP_OUTLINE = 0x4D000000
  C_HOVER_SOFT = 0x1F000000
  C_BTN_OFF_STROKE = 0x14000000
  C_SCROLL_THUMB = 0x40000000
  C_TITLE_HOVER = 0x2EFFFFFF
  C_ACCENT_TEXT = 0xFF121212
  C_DANGER_HOVER = 0x1FB3261E
  if (n == "white") {
    THEME_BG_RGB = 0xF3F3F5
    THEME_TITLE_RGB = 0xE3E4E8
    C_WIN_BG = 0xFFF3F3F5
    C_TITLE_BG = 0xFFE3E4E8
    C_TEXT = 0xFF1D1D21
    C_TEXT2 = 0xFF52525A
    C_TEXT3 = 0xFF86868E
    C_CARD = 0x0D000000
    C_CARD_HOVER = 0x18000000
    C_TITLE_TEXT = 0xFF1D1D21
    C_TITLE_ICON = 0xFF52525A
    C_TITLE_HOVER = 0x1F000000
    C_DANGER = 0xFFC42B1C
    C_ACCENT = 0xFF1D1D21
    C_ACCENT_TEXT = 0xFF1D1D21
    C_ACCENT_HOVER = 0xFF000000
    C_ACCENT_FILL = 0xFF1D1D21
    C_ACCENT_FILL_HOVER = 0xFF3A3A3A
    C_ACCENT_INK = 0xFFF3F3F5
    C_ACCENT_SOFT = 0x14000000
  } else if (n == "red") {
    THEME_BG_RGB = 0xF2A9AF
    THEME_TITLE_RGB = 0xCB4253
    C_WIN_BG = 0xFFF2A9AF
    C_TITLE_BG = 0xFFCB4253
    C_TEXT = 0xFF3B0A10
    C_TEXT2 = 0xFF5C1B22
    C_TEXT3 = 0xFF7C3B43
    C_TITLE_TEXT = 0xFFFFF2F3
    C_TITLE_ICON = 0xC0FFF2F3
    C_DANGER = 0xFF8F0F1C
    C_ACCENT = 0xFFA8162A
    C_ACCENT_TEXT = 0xFFA8162A
    C_ACCENT_HOVER = 0xFFC01D33
    C_ACCENT_FILL = 0xFFA8162A
    C_ACCENT_FILL_HOVER = 0xFFBD1B30
    C_ACCENT_INK = 0xFFFFF5F6
    C_ACCENT_SOFT = 0x26A8162A
  } else if (n == "blue") {
    THEME_BG_RGB = 0xA9C7EC
    THEME_TITLE_RGB = 0x4479B8
    C_WIN_BG = 0xFFA9C7EC
    C_TITLE_BG = 0xFF4479B8
    C_TEXT = 0xFF0A2440
    C_TEXT2 = 0xFF1E4168
    C_TEXT3 = 0xFF3E6187
    C_TITLE_TEXT = 0xFFEFF5FF
    C_TITLE_ICON = 0xC0EFF5FF
    C_DANGER = 0xFFB3261E
    C_ACCENT = 0xFF1560B0
    C_ACCENT_TEXT = 0xFF1560B0
    C_ACCENT_HOVER = 0xFF1F71C6
    C_ACCENT_FILL = 0xFF1560B0
    C_ACCENT_FILL_HOVER = 0xFF1C6CC0
    C_ACCENT_INK = 0xFFEFF6FF
    C_ACCENT_SOFT = 0x261560B0
  } else if (n == "green") {
    THEME_BG_RGB = 0xABD9B4
    THEME_TITLE_RGB = 0x46925F
    C_WIN_BG = 0xFFABD9B4
    C_TITLE_BG = 0xFF46925F
    C_TEXT = 0xFF0A2A13
    C_TEXT2 = 0xFF1F4B2A
    C_TEXT3 = 0xFF3F6C4A
    C_TITLE_TEXT = 0xFFECFAEF
    C_TITLE_ICON = 0xC0ECFAEF
    C_DANGER = 0xFFB3261E
    C_ACCENT = 0xFF1B7A3C
    C_ACCENT_TEXT = 0xFF1B7A3C
    C_ACCENT_HOVER = 0xFF228D4A
    C_ACCENT_FILL = 0xFF1B7A3C
    C_ACCENT_FILL_HOVER = 0xFF218749
    C_ACCENT_INK = 0xFFF0FBF2
    C_ACCENT_SOFT = 0x261B7A3C
  } else if (n == "purple") {
    THEME_BG_RGB = 0xC9B5EA
    THEME_TITLE_RGB = 0x7B5CBB
    C_WIN_BG = 0xFFC9B5EA
    C_TITLE_BG = 0xFF7B5CBB
    C_TEXT = 0xFF200E3A
    C_TEXT2 = 0xFF3B2263
    C_TEXT3 = 0xFF5B4185
    C_TITLE_TEXT = 0xFFF5EFFF
    C_TITLE_ICON = 0xC0F5EFFF
    C_DANGER = 0xFFB3261E
    C_ACCENT = 0xFF6A3FC0
    C_ACCENT_TEXT = 0xFF6A3FC0
    C_ACCENT_HOVER = 0xFF7A50D0
    C_ACCENT_FILL = 0xFF6A3FC0
    C_ACCENT_FILL_HOVER = 0xFF7750CB
    C_ACCENT_INK = 0xFFF7F2FF
    C_ACCENT_SOFT = 0x266A3FC0
  } else {
    THEME_BG_RGB = 0xA0A0A0
    THEME_TITLE_RGB = 0x2C2C2C
    C_WIN_BG = 0xFFA0A0A0
    C_TITLE_BG = 0xFF2C2C2C
    C_TEXT = 0xFF121212
    C_TEXT2 = 0xFF3A3A3A
    C_TEXT3 = 0xFF575757
    C_TITLE_TEXT = 0xFFF5F5F5
    C_TITLE_ICON = 0xB8FFFFFF
    C_DANGER = 0xFFB3261E
    C_ACCENT = 0xFF3A3A3A
    C_ACCENT_TEXT = 0xFF121212
    C_ACCENT_HOVER = 0xFF121212
    C_ACCENT_FILL = 0xFF3A3A3A
    C_ACCENT_FILL_HOVER = 0xFF4A4A4A
    C_ACCENT_INK = 0xFFFFFFFF
    C_ACCENT_SOFT = 0x1F000000
  }
}

/* ==================== 窗口背景图片 ==================== */

var BG_IMAGE_PATH: String = ""
var BG_IMAGE: CPointer<Unit> = CPointer<Unit>()

/** 设置窗口背景图片；空路径表示不显示图片、恢复主题色 */
func setBackgroundImage(path: String): Unit {
  let p = path.trimAscii()
  if (p == BG_IMAGE_PATH) {
    return
  }
  let old = BG_IMAGE_PATH
  BG_IMAGE_PATH = p
  if (p.isEmpty()) {
    BG_IMAGE = CPointer<Unit>()
    return
  }
  BG_IMAGE = loadImage(p)
  if (BG_IMAGE.isNull()) {
    logLine("background image load failed: ${p}")
  }
  if (!old.isEmpty() && old != p) {
    dropImageCache(old)
  }
}

/** 窗口底色 + 顶部一条主题色深调的标题栏（圆角只保留上方）；设置了背景图片时，
    图片按 cover 铺满内容区并罩一层主题色薄纱，标题栏始终为不透明主题色 */
func paintChrome(p: Painter, w: Int32, h: Int32, radius: Int32, bandH: Int32, bg: UInt32, band: UInt32): Unit {
  p.fillRound(0, 0, w, h, radius, bg)
  if (!BG_IMAGE.isNull()) {
    let a = Int32((bg >> 24) & 0xFF)
    p.imageCover(BG_IMAGE, 0, 0, w, h, a, radius)
    p.fillRound(0, 0, w, h, radius, argb(a * 90 / 255, THEME_BG_RGB))
  }
  if (bandH <= 0) {
    return
  }
  p.fillRound(0, 0, w, bandH, radius, band)
  if (bandH > radius) {
    p.fillRect(0, bandH - radius, w, radius, band)
  }
}

/** 不显示背景图片的纯主题色窗体（对话框等小窗口用） */
func paintChromeFlat(p: Painter, w: Int32, h: Int32, radius: Int32, bandH: Int32, bg: UInt32, band: UInt32): Unit {
  p.fillRound(0, 0, w, h, radius, bg)
  if (bandH <= 0) {
    return
  }
  p.fillRound(0, 0, w, bandH, radius, band)
  if (bandH > radius) {
    p.fillRect(0, bandH - radius, w, radius, band)
  }
}

/* ==================== 绘制器 ==================== */

class Rect {
  var x: Int32 = 0
  var y: Int32 = 0
  var w: Int32 = 0
  var h: Int32 = 0

  init(x: Int32, y: Int32, w: Int32, h: Int32) {
    this.x = x
    this.y = y
    this.w = w
    this.h = h
  }

  func contains(px: Int32, py: Int32): Bool {
    return px >= x && py >= y && px < x + w && py < y + h
  }

  func right(): Int32 {
    return x + w
  }

  func bottom(): Int32 {
    return y + h
  }
}

class IconReq {
  var icon: CPointer<Unit> = CPointer<Unit>()
  var x: Int32 = 0
  var y: Int32 = 0
  var w: Int32 = 0
  var h: Int32 = 0
  var clip: Bool = false
  var cx: Int32 = 0
  var cy: Int32 = 0
  var cw: Int32 = 0
  var ch: Int32 = 0
}

var FONT_FAMILY: CPointer<Unit> = CPointer<Unit>()
var FONT_CACHE: HashMap<String, CPointer<Unit>> = HashMap<String, CPointer<Unit>>()
var FMT_LEFT: CPointer<Unit> = CPointer<Unit>()
var FMT_CENTER: CPointer<Unit> = CPointer<Unit>()
var FMT_RIGHT: CPointer<Unit> = CPointer<Unit>()
var FMT_LEFT_MID: CPointer<Unit> = CPointer<Unit>()
var FMT_CENTER_MID: CPointer<Unit> = CPointer<Unit>()
var FMT_RIGHT_MID: CPointer<Unit> = CPointer<Unit>()
var IMG_CACHE: HashMap<String, CPointer<Unit>> = HashMap<String, CPointer<Unit>>()
var THUMB_CACHE: HashMap<String, CPointer<Unit>> = HashMap<String, CPointer<Unit>>()

func initGdiplus(): Bool {
  var token: UIntNative = 0
  var inp = GdiplusStartupInput()
  let rc = unsafe { GdiplusStartup(inout token, inout inp, CPointer<Unit>()) }
  if (rc != 0) {
    logLine("GdiplusStartup failed rc=${rc}")
    return false
  }
  var famName = toWide("Microsoft YaHei UI")
  var fam: CPointer<Unit> = CPointer<Unit>()
  unsafe { GdipCreateFontFamilyFromName(famName, CPointer<Unit>(), inout fam) }
  freeWide(famName)
  if (fam.isNull()) {
    famName = toWide("Microsoft YaHei")
    unsafe { GdipCreateFontFamilyFromName(famName, CPointer<Unit>(), inout fam) }
    freeWide(famName)
  }
  if (fam.isNull()) {
    famName = toWide("Segoe UI")
    unsafe { GdipCreateFontFamilyFromName(famName, CPointer<Unit>(), inout fam) }
    freeWide(famName)
  }
  FONT_FAMILY = fam
  FMT_LEFT = makeFormat(0, 0)
  FMT_CENTER = makeFormat(1, 0)
  FMT_RIGHT = makeFormat(2, 0)
  FMT_LEFT_MID = makeFormat(0, 1)
  FMT_CENTER_MID = makeFormat(1, 1)
  FMT_RIGHT_MID = makeFormat(2, 1)
  return true
}

func makeFormat(align: Int32, lineAlign: Int32): CPointer<Unit> {
  var f: CPointer<Unit> = CPointer<Unit>()
  unsafe { GdipCreateStringFormat(0x1000, 0, inout f) }
  unsafe { GdipSetStringFormatAlign(f, align) }
  unsafe { GdipSetStringFormatLineAlign(f, lineAlign) }
  unsafe { GdipSetStringFormatTrimming(f, 3) }
  return f
}

func fontOf(size: Int32, bold: Bool): CPointer<Unit> {
  let key = "${size}|${bold}|${UI_SCALE}"
  if (FONT_CACHE.contains(key)) {
    return FONT_CACHE[key]
  }
  var f: CPointer<Unit> = CPointer<Unit>()
  let style: Int32 = if (bold) { 1 } else { 0 }
  // UnitPixel 字体不随 world transform 缩放，需显式乘 DPI 比例
  unsafe { GdipCreateFont(FONT_FAMILY, Float32(size) * UI_SCALE, style, 2, inout f) }
  FONT_CACHE[key] = f
  return f
}

func formatOf(align: Int32, mid: Bool): CPointer<Unit> {
  if (mid) {
    if (align == 1) { return FMT_CENTER_MID }
    if (align == 2) { return FMT_RIGHT_MID }
    return FMT_LEFT_MID
  }
  if (align == 1) { return FMT_CENTER }
  if (align == 2) { return FMT_RIGHT }
  return FMT_LEFT
}

func loadImage(path: String): CPointer<Unit> {
  if (IMG_CACHE.contains(path)) {
    return IMG_CACHE[path]
  }
  var img: CPointer<Unit> = CPointer<Unit>()
  let w = toWide(path)
  unsafe { GdipLoadImageFromFile(w, inout img) }
  freeWide(w)
  IMG_CACHE[path] = img
  return img
}

func imageWidth(img: CPointer<Unit>): Int32 {
  var v: UInt32 = 0
  unsafe { GdipGetImageWidth(img, inout v) }
  return Int32(v)
}

/** 按目标尺寸预生成缩略图并缓存：避免每帧对原图做高质量缩放导致拖拽卡顿 */
func loadThumb(path: String, w: Int32, h: Int32): CPointer<Unit> {
  if (w <= 0 || h <= 0) {
    return CPointer<Unit>()
  }
  let pxw = Int32(Float32(w) * UI_SCALE) + 1
  let pxh = Int32(Float32(h) * UI_SCALE) + 1
  let key = "${path}|${pxw}x${pxh}"
  if (THUMB_CACHE.contains(key)) {
    return THUMB_CACHE[key]
  }
  let img = loadImage(path)
  var thumb: CPointer<Unit> = CPointer<Unit>()
  if (!img.isNull()) {
    unsafe { GdipGetImageThumbnail(img, pxw, pxh, inout thumb, CPointer<Unit>(), CPointer<Unit>()) }
  }
  THUMB_CACHE[key] = thumb
  return thumb
}

func imageHeight(img: CPointer<Unit>): Int32 {
  var v: UInt32 = 0
  unsafe { GdipGetImageHeight(img, inout v) }
  return Int32(v)
}

/** 条目删除时释放图片缓存，避免历史图片长期占用内存 */
func dropImageCache(path: String): Unit {
  if (IMG_CACHE.contains(path)) {
    let img = IMG_CACHE[path]
    if (!img.isNull()) {
      unsafe { GdipDisposeImage(img) }
    }
    IMG_CACHE.remove(path)
  }
  let prefix = path + "|"
  let keys = ArrayList<String>()
  for ((k, _) in THUMB_CACHE) {
    if (k.startsWith(prefix)) {
      keys.add(k)
    }
  }
  for (k in keys) {
    let t = THUMB_CACHE[k]
    if (!t.isNull()) {
      unsafe { GdipDisposeImage(t) }
    }
    THUMB_CACHE.remove(k)
  }
}

/** 绘制到 32bpp DIB，再以 UpdateLayeredWindow 贴到窗口 */
class Painter {
  var w: Int32 = 0
  var h: Int32 = 0
  var scale: Float32 = 1.0
  var screenDc: CPointer<Unit> = CPointer<Unit>()
  var memDc: CPointer<Unit> = CPointer<Unit>()
  var dib: CPointer<Unit> = CPointer<Unit>()
  var g: CPointer<Unit> = CPointer<Unit>()
  var icons: ArrayList<IconReq> = ArrayList<IconReq>()
  var clipSet: Bool = false
  var clipX: Int32 = 0
  var clipY: Int32 = 0
  var clipW: Int32 = 0
  var clipH: Int32 = 0

  init(w: Int32, h: Int32, scale: Float32) {
    this.w = if (w < 1) { 1 } else { w }
    this.h = if (h < 1) { 1 } else { h }
    this.scale = scale
    this.screenDc = unsafe { GetDC(CPointer<Unit>()) }
    this.memDc = unsafe { CreateCompatibleDC(screenDc) }
    var bi = BITMAPINFO()
    bi.header.biSize = UInt32(40)
    bi.header.biWidth = Int32(Float32(this.w) * scale)
    bi.header.biHeight = -Int32(Float32(this.h) * scale)
    bi.header.biPlanes = UInt16(1)
    bi.header.biBitCount = UInt16(32)
    var bits: CPointer<Unit> = CPointer<Unit>()
    this.dib = unsafe { CreateDIBSection(memDc, inout bi, 0, inout bits, CPointer<Unit>(), 0) }
    unsafe { SelectObject(memDc, dib) }
    var gfx: CPointer<Unit> = CPointer<Unit>()
    unsafe { GdipCreateFromHDC(memDc, inout gfx) }
    this.g = gfx
    unsafe { GdipSetSmoothingMode(g, 4) }
    unsafe { GdipSetTextRenderingHint(g, 4) }
    unsafe { GdipSetInterpolationMode(g, 7) }
    unsafe { GdipScaleWorldTransform(g, scale, scale, 1) }
  }

  func fillRect(x: Int32, y: Int32, w: Int32, h: Int32, color: UInt32): Unit {
    var b: CPointer<Unit> = CPointer<Unit>()
    unsafe { GdipCreateSolidFill(color, inout b) }
    var rf = rectF(x, y, w, h)
    unsafe { GdipFillPath(g, b, pathOfRect(x, y, w, h, 0)) }
    unsafe { GdipDeleteBrush(b) }
  }

  func fillRound(x: Int32, y: Int32, w: Int32, h: Int32, r: Int32, color: UInt32): Unit {
    if (w <= 0 || h <= 0) {
      return
    }
    var b: CPointer<Unit> = CPointer<Unit>()
    unsafe { GdipCreateSolidFill(color, inout b) }
    let p = roundPath(x, y, w, h, r)
    unsafe { GdipFillPath(g, b, p) }
    unsafe { GdipDeletePath(p) }
    unsafe { GdipDeleteBrush(b) }
  }

  func strokeRound(x: Int32, y: Int32, w: Int32, h: Int32, r: Int32, color: UInt32, width: Int32): Unit {
    strokeRoundF(x, y, w, h, r, color, Float32(width))
  }

  func strokeRoundF(x: Int32, y: Int32, w: Int32, h: Int32, r: Int32, color: UInt32, width: Float32): Unit {
    if (w <= 0 || h <= 0) {
      return
    }
    var pen: CPointer<Unit> = CPointer<Unit>()
    unsafe { GdipCreatePen1(color, width, 2, inout pen) }
    let p = roundPath(x, y, w, h, r)
    unsafe { GdipDrawPath(g, pen, p) }
    unsafe { GdipDeletePath(p) }
    unsafe { GdipDeletePen(pen) }
  }

  func line(x1: Int32, y1: Int32, x2: Int32, y2: Int32, color: UInt32, width: Int32): Unit {
    lineF(x1, y1, x2, y2, color, Float32(width))
  }

  func lineF(x1: Int32, y1: Int32, x2: Int32, y2: Int32, color: UInt32, width: Float32): Unit {
    var pen: CPointer<Unit> = CPointer<Unit>()
    unsafe { GdipCreatePen1(color, width, 2, inout pen) }
    var p: CPointer<Unit> = CPointer<Unit>()
    unsafe { GdipCreatePath(0, inout p) }
    unsafe { GdipAddPathLine(p, Float32(x1), Float32(y1), Float32(x2), Float32(y2)) }
    unsafe { GdipDrawPath(g, pen, p) }
    unsafe { GdipDeletePath(p) }
    unsafe { GdipDeletePen(pen) }
  }

  /** align: 0 左 1 中 2 右；mid=true 垂直居中 */
  func text(s: String, x: Int32, y: Int32, w: Int32, hgt: Int32, size: Int32, color: UInt32, bold: Bool, align: Int32, mid: Bool): Unit {
    if (s.isEmpty() || w <= 0) {
      return
    }
    let font = fontOf(size, bold)
    var b: CPointer<Unit> = CPointer<Unit>()
    unsafe { GdipCreateSolidFill(color, inout b) }
    let wp = toWide(s)
    // 文字按设备像素排版：临时撤掉 world transform，避免单位换算歧义
    unsafe {
      GdipResetWorldTransform(g)
      var rf = rectF(Int32(Float32(x) * scale), Int32(Float32(y) * scale),
        Int32(Float32(w) * scale), Int32(Float32(hgt) * scale))
      GdipDrawString(g, wp, -1, font, inout rf, formatOf(align, mid), b)
      GdipScaleWorldTransform(g, scale, scale, 1)
    }
    freeWide(wp)
    unsafe { GdipDeleteBrush(b) }
  }

  func textAt(s: String, x: Int32, y: Int32, size: Int32, color: UInt32, bold: Bool): Unit {
    text(s, x, y, 4000, size + 8, size, color, bold, 0, false)
  }

  func measure(s: String, size: Int32, bold: Bool): Int32 {
    if (s.isEmpty()) {
      return 0
    }
    let font = fontOf(size, bold)
    let wp = toWide(s)
    var rf = rectF(0, 0, 4000, 400)
    var bounds = rectF(0, 0, 0, 0)
    unsafe {
      GdipResetWorldTransform(g)
      GdipMeasureString(g, wp, -1, font, inout rf, FMT_LEFT, inout bounds, CPointer<Int32>(), CPointer<Int32>())
      GdipScaleWorldTransform(g, scale, scale, 1)
    }
    freeWide(wp)
    let v = Int32(bounds.w / scale) + 1
    return v
  }

  func image(path: String, x: Int32, y: Int32, w: Int32, hgt: Int32): Unit {
    let img = loadImage(path)
    if (img.isNull()) {
      return
    }
    unsafe { GdipDrawImageRectI(g, img, x, y, w, hgt) }
  }

  /** 用缓存缩略图绘制：大图/照片场景下比直接缩放原图快一个数量级 */
  func thumb(path: String, x: Int32, y: Int32, w: Int32, hgt: Int32): Unit {
    let img = loadThumb(path, w, hgt)
    if (img.isNull()) {
      image(path, x, y, w, hgt)
      return
    }
    unsafe { GdipDrawImageRectI(g, img, x, y, w, hgt) }
  }

  /** 背景图 cover 铺满矩形（保持比例、居中裁剪），alpha 为整体不透明度，圆角裁剪 */
  func imageCover(img: CPointer<Unit>, x: Int32, y: Int32, w: Int32, hgt: Int32, alpha: Int32, radius: Int32): Unit {
    if (img.isNull() || w <= 0 || hgt <= 0) {
      return
    }
    let iw = imageWidth(img)
    let ih = imageHeight(img)
    if (iw <= 0 || ih <= 0) {
      return
    }
    var sw = iw
    var sh = ih
    if (Int64(iw) * Int64(hgt) > Int64(w) * Int64(ih)) {
      sw = Int32(Int64(ih) * Int64(w) / Int64(hgt))
      if (sw > iw) { sw = iw }
    } else {
      sh = Int32(Int64(iw) * Int64(hgt) / Int64(w))
      if (sh > ih) { sh = ih }
    }
    let sx = (iw - sw) / 2
    let sy = (ih - sh) / 2
    let a = clampI(Int64(alpha), 0, 255)
    var attrs: CPointer<Unit> = CPointer<Unit>()
    var mat: CPointer<Float32> = CPointer<Float32>()
    if (a < 255) {
      unsafe { GdipCreateImageAttributes(inout attrs) }
      unsafe { mat = LibC.malloc<Float32>(count: 25) }
      var i: Int64 = 0
      while (i < 25) {
        let v: Float32 = if (i == 0 || i == 6 || i == 12 || i == 18 || i == 24) { 1.0 } else { 0.0 }
        unsafe { mat.write(i, v) }
        i++
      }
      unsafe { mat.write(18, Float32(a) / 255.0) }
      unsafe { GdipSetImageAttributesColorMatrix(attrs, 0, 1, mat, CPointer<Unit>(), 0) }
    }
    unsafe {
      if (radius > 0) {
        let cp = roundPath(x, y, w, hgt, radius)
        GdipSetClipPath(g, cp, 0)
        GdipDeletePath(cp)
      } else {
        GdipSetClipRect(g, Float32(x), Float32(y), Float32(w), Float32(hgt), 0)
      }
      GdipDrawImageRectRectI(g, img, x, y, w, hgt, sx, sy, sw, sh, 2, attrs,
        CPointer<Unit>(), CPointer<Unit>())
      GdipResetClip(g)
    }
    if (!attrs.isNull()) {
      unsafe { GdipDisposeImageAttributes(attrs) }
    }
    if (!mat.isNull()) {
      unsafe { LibC.free(mat) }
    }
  }

  /** 由调用方保证 hicon 生命周期；结束时统一用 DrawIconEx 画 */
  func icon(hicon: CPointer<Unit>, x: Int32, y: Int32, size: Int32): Unit {
    if (hicon.isNull()) {
      return
    }
    let r = IconReq()
    r.icon = hicon
    r.x = Int32(Float32(x) * scale)
    r.y = Int32(Float32(y) * scale)
    r.w = Int32(Float32(size) * scale)
    r.h = Int32(Float32(size) * scale)
    // DrawIconEx 是 GDI 调用，不受 GDI+ clip 约束，裁剪区需随图标一起记录
    r.clip = clipSet
    if (clipSet) {
      r.cx = Int32(Float32(clipX) * scale)
      r.cy = Int32(Float32(clipY) * scale)
      r.cw = Int32(Float32(clipW) * scale)
      r.ch = Int32(Float32(clipH) * scale)
    }
    icons.add(r)
  }

  func clip(x: Int32, y: Int32, w: Int32, hgt: Int32): Unit {
    clipSet = true
    clipX = x
    clipY = y
    clipW = w
    clipH = hgt
    unsafe {
      GdipResetWorldTransform(g)
      GdipSetClipRect(g, Float32(x) * scale, Float32(y) * scale,
        Float32(w) * scale, Float32(hgt) * scale, 0)
      GdipScaleWorldTransform(g, scale, scale, 1)
    }
  }

  func unclip(): Unit {
    clipSet = false
    unsafe { GdipResetClip(g) }
  }

  func drawIcons(): Unit {
    for (r in icons) {
      if (r.clip) {
        let sv = unsafe { SaveDC(memDc) }
        unsafe { IntersectClipRect(memDc, r.cx, r.cy, r.cx + r.cw, r.cy + r.ch) }
        unsafe { DrawIconEx(memDc, r.x, r.y, r.icon, r.w, r.h, 0, CPointer<Unit>(), 3) }
        unsafe { RestoreDC(memDc, sv) }
      } else {
        unsafe { DrawIconEx(memDc, r.x, r.y, r.icon, r.w, r.h, 0, CPointer<Unit>(), 3) }
      }
    }
  }

  func end(hwnd: CPointer<Unit>): Unit {
    unsafe { GdipDeleteGraphics(g) }
    drawIcons()
    var ptSrc = POINT2()
    var size = SIZE2()
    size.cx = Int32(Float32(w) * scale)
    size.cy = Int32(Float32(h) * scale)
    var blend = BLENDFUNCTION()
    blend.BlendOp = 0
    blend.SourceConstantAlpha = 255
    blend.AlphaFormat = AC_SRC_ALPHA
    unsafe { UpdateLayeredWindow(hwnd, screenDc, CPointer<POINT2>(), inout size, memDc, inout ptSrc, 0, inout blend, ULW_ALPHA) }
    unsafe {
      DeleteObject(dib)
      DeleteDC(memDc)
      ReleaseDC(CPointer<Unit>(), screenDc)
    }
  }

  /** 只用于测量：不贴图，直接释放资源 */
  func dispose(): Unit {
    unsafe { GdipDeleteGraphics(g) }
    unsafe {
      DeleteObject(dib)
      DeleteDC(memDc)
      ReleaseDC(CPointer<Unit>(), screenDc)
    }
  }

  /** 非分层窗口：直接 BitBlt 到窗口 DC（对话框/设置窗口用） */
  func endBlit(hwnd: CPointer<Unit>): Unit {
    unsafe { GdipDeleteGraphics(g) }
    drawIcons()
    let dc = unsafe { GetDC(hwnd) }
    let pw = Int32(Float32(w) * scale)
    let ph = Int32(Float32(h) * scale)
    unsafe { BitBlt(dc, 0, 0, pw, ph, memDc, 0, 0, 0x00CC0020) }
    unsafe { ReleaseDC(hwnd, dc) }
    unsafe {
      DeleteObject(dib)
      DeleteDC(memDc)
      ReleaseDC(CPointer<Unit>(), screenDc)
    }
  }
}

func rectF(x: Int32, y: Int32, w: Int32, h: Int32): RectF {
  var r = RectF()
  r.x = Float32(x)
  r.y = Float32(y)
  r.w = Float32(w)
  r.h = Float32(h)
  return r
}

func pathOfRect(x: Int32, y: Int32, w: Int32, h: Int32, r: Int32): CPointer<Unit> {
  var p: CPointer<Unit> = CPointer<Unit>()
  unsafe { GdipCreatePath(0, inout p) }
  if (r <= 0) {
    unsafe {
      GdipAddPathLine(p, Float32(x), Float32(y), Float32(x + w), Float32(y))
      GdipAddPathLine(p, Float32(x + w), Float32(y), Float32(x + w), Float32(y + h))
      GdipAddPathLine(p, Float32(x + w), Float32(y + h), Float32(x), Float32(y + h))
      GdipAddPathLine(p, Float32(x), Float32(y + h), Float32(x), Float32(y))
      GdipClosePathFigure(p)
    }
  }
  return p
}

func roundPath(x: Int32, y: Int32, w: Int32, h: Int32, r0: Int32): CPointer<Unit> {
  var p: CPointer<Unit> = CPointer<Unit>()
  unsafe { GdipCreatePath(0, inout p) }
  var r = r0
  let maxR = Int32(min(Int32(min(w, h)) / 2, 1000))
  if (r > maxR) {
    r = maxR
  }
  if (r <= 0) {
    unsafe {
      GdipAddPathLine(p, Float32(x), Float32(y), Float32(x + w), Float32(y))
      GdipAddPathLine(p, Float32(x + w), Float32(y), Float32(x + w), Float32(y + h))
      GdipAddPathLine(p, Float32(x + w), Float32(y + h), Float32(x), Float32(y + h))
      GdipAddPathLine(p, Float32(x), Float32(y + h), Float32(x), Float32(y))
      GdipClosePathFigure(p)
    }
    return p
  }
  let d = r * 2
  unsafe {
    GdipAddPathArc(p, Float32(x), Float32(y), Float32(d), Float32(d), 180.0, 90.0)
    GdipAddPathLine(p, Float32(x + r), Float32(y), Float32(x + w - r), Float32(y))
    GdipAddPathArc(p, Float32(x + w - d), Float32(y), Float32(d), Float32(d), 270.0, 90.0)
    GdipAddPathLine(p, Float32(x + w), Float32(y + r), Float32(x + w), Float32(y + h - r))
    GdipAddPathArc(p, Float32(x + w - d), Float32(y + h - d), Float32(d), Float32(d), 0.0, 90.0)
    GdipAddPathLine(p, Float32(x + w - r), Float32(y + h), Float32(x + r), Float32(y + h))
    GdipAddPathArc(p, Float32(x), Float32(y + h - d), Float32(d), Float32(d), 90.0, 90.0)
    GdipAddPathLine(p, Float32(x), Float32(y + h - r), Float32(x), Float32(y + r))
    GdipClosePathFigure(p)
  }
  return p
}
/** 托盘图标：优先取 exe 内嵌的应用图标，未嵌入时回退到程序绘制 */
func makeTrayIcon(): CPointer<Unit> {
  let shared = resourceIcon()
  if (!shared.isNull()) {
    let copy = unsafe { CopyIcon(shared) }
    if (!copy.isNull()) {
      return copy
    }
  }
  let p = Painter(32, 32, 1.0)
  p.fillRound(1, 1, 30, 30, 10, 0xFF14161E)
  var path: CPointer<Unit> = CPointer<Unit>()
  unsafe { GdipCreatePath(0, inout path) }
  let xs: Array<Float32> = [24.31, 16.0, 7.69, 7.69, 16.0, 24.31]
  let ys: Array<Float32> = [20.8, 25.6, 20.8, 11.2, 6.4, 11.2]
  var i: Int64 = 0
  while (i < 6) {
    let j = (i + 1) % 6
    unsafe { GdipAddPathLine(path, xs[i], ys[i], xs[j], ys[j]) }
    i++
  }
  var brush: CPointer<Unit> = CPointer<Unit>()
  unsafe { GdipCreateSolidFill(0xFF4DA3FF, inout brush) }
  unsafe { GdipFillPath(p.g, brush, path) }
  unsafe { GdipDeleteBrush(brush) }
  var pen: CPointer<Unit> = CPointer<Unit>()
  unsafe { GdipCreatePen1(0xFF14161E, 2.0, 2, inout pen) }
  unsafe { GdipDrawPath(p.g, pen, path) }
  unsafe { GdipDeletePen(pen) }
  unsafe { GdipDeletePath(path) }
  let zero = zeroBuf(128)
  let mask = unsafe { CreateBitmap(32, 32, 1, 1, zero) }
  freeBuf(zero)
  let info = zeroBuf(32)
  putI32(info, 0, 1)
  putPtr(info, 2, mask)
  putPtr(info, 3, p.dib)
  let icon = unsafe { CreateIconIndirect(info) }
  freeBuf(info)
  if (!mask.isNull()) {
    unsafe { DeleteObject(mask) }
  }
  p.dispose()
  return icon
}
