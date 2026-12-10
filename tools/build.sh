#!/usr/bin/env bash
# 构建零进制 快捷桌面（仓颉 1.2.1 cjnative）
# 产物: build/zerohex.exe + 运行所需 DLL
set -e
cd "$(dirname "$0")/.."
CJ=${CANGJIE_HOME:-D:/Tools/DevTools/Huawei/cangjie}
export PATH="$CJ/bin:$CJ/tools/bin:$PATH"
OUT_DIR=build
mkdir -p "$OUT_DIR"

cjc.exe -O2 -o "$OUT_DIR/zerohex.exe" \
  src/win.cj src/gfx.cj src/app.cj src/db.cj src/system.cj src/clip.cj \
  src/ui_widgets.cj src/ui_dialog.cj src/ui_quickbar.cj src/ui_desk.cj src/ui_settings.cj src/ui_clip.cj src/ui_rules.cj src/ui_hotkeys.cj \
  src/main.cj \
  --link-options "C:\Windows\System32\user32.dll C:\Windows\System32\gdi32.dll C:\Windows\System32\gdiplus.dll C:\Windows\System32\shell32.dll C:\Windows\System32\advapi32.dll C:\Windows\System32\ole32.dll C:\Windows\System32\comdlg32.dll C:\Windows\System32\imm32.dll C:\Windows\System32\winsqlite3.dll /SUBSYSTEM:WINDOWS"

cp "$CJ"/runtime/lib/windows_x86_64_cjnative/*.dll "$OUT_DIR"/

# 把 assets/zerohex.ico 嵌入 exe（资源组 id 1，托盘与文件图标共用）
if [ -f assets/zerohex.ico ]; then
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/embed_icon.ps1 \
    -Exe "$(pwd -W)/$OUT_DIR/zerohex.exe" -Ico "$(pwd -W)/assets/zerohex.ico"
fi
echo "build ok: $OUT_DIR/zerohex.exe"