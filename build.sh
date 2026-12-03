#!/bin/bash
# ============================================================
# Markdown Converter for macOS —— 构建脚本
#
# 用法:
#   ./build.sh                 构建 Swift 图形界面版（本地构建：会写入 config.json）
#   ./build.sh --release       同上，但不写 config.json（用于发布），并打包 zip
#   ./build.sh --droplet-only  只构建旧的 AppleScript 拖放小应用（不需要 Swift）
#
# 产物: dist/Markdown 转换器.app   （--release 另有 dist/*.zip）
# 依赖: macOS；Swift 版需要 Xcode Command Line Tools (xcode-select --install)
# ============================================================
set -euo pipefail

APP_NAME="Markdown 转换器"
OUT_DIR="dist"
MIN_MACOS="12.0"
APP_VERSION="1.1.1"   # CFBundleShortVersionString; bump for every release
APP_BUILD="3"       # CFBundleVersion; bump for every release
BUNDLE_ID="com.local.markdown-converter"
MODE="local"   # local | release | droplet

for arg in "$@"; do
  case "$arg" in
    --release) MODE="release" ;;
    --droplet-only) MODE="droplet" ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "未知参数: $arg" >&2; exit 2 ;;
  esac
done

mkdir -p "$OUT_DIR"
APP_BUNDLE="$OUT_DIR/$APP_NAME.app"

# ------------------------------------------------------------
# 选择 Python（droplet 需要把路径写进脚本；local 构建写进 config.json）
# ------------------------------------------------------------
select_python() {
  echo "==> 检查 Python 与 markitdown 依赖"
  PY_BIN="${PYTHON:-}"
  if [ -z "$PY_BIN" ]; then
    if [ -x "$HOME/.venvs/markitdown/bin/python" ]; then
      PY_BIN="$HOME/.venvs/markitdown/bin/python"
    elif command -v python3 >/dev/null 2>&1; then
      PY_BIN="$(command -v python3)"
    else
      echo "错误：未找到 python3，请先安装 Python 3.10+" >&2
      exit 1
    fi
  fi

  PY_HAS_MARKITDOWN=1
  if ! "$PY_BIN" -c "import markitdown" >/dev/null 2>&1; then
    echo "==> 未检测到 markitdown，正在安装（含 PDF / Word / PPT / Excel 支持）..."
    if ! "$PY_BIN" -m pip install --user "markitdown[pdf,docx,pptx,xlsx]"; then
      PY_HAS_MARKITDOWN=0
      if [ "$MODE" = "droplet" ]; then
        # 旧版 droplet 把 Python 路径写死在脚本里，装不上就没法用
        echo "错误：无法为 $PY_BIN 安装 markitdown。" >&2
        echo "      请改用已装好的环境，例如：PYTHON=~/.local/pipx/venvs/markitdown/bin/python ./build.sh --droplet-only" >&2
        exit 1
      fi
      # Swift 版会在运行时自己查找 markitdown，所以这里只警告
      echo "警告：无法为 $PY_BIN 安装 markitdown（Homebrew/系统 Python 通常禁止 pip --user）。" >&2
      echo "      继续构建：应用运行时会自动查找 pipx / venv 里的 markitdown，也可在 app 里「选择 Python…」。" >&2
      echo "      推荐先安装：pipx install \"markitdown[pdf,docx,pptx,xlsx]\"" >&2
    fi
  fi
}

# ------------------------------------------------------------
# 旧版：AppleScript 拖放小应用（行为与原来完全一致）
# ------------------------------------------------------------
build_droplet() {
  select_python
  echo "==> 编译 AppleScript 拖放应用"
  rm -rf "$APP_BUNDLE"
  local tmp_as="$OUT_DIR/main_tmp.applescript"
  # 把 AppleScript 中的 Python 路径占位符替换为实际路径
  sed "s|__PYTHON_PATH__|$PY_BIN|" main.applescript > "$tmp_as"
  # osacompile 对含空格/中文的输出路径不稳定，先编译为无空格名再重命名
  osacompile -o "$OUT_DIR/MarkdownConverter.app" "$tmp_as"
  rm -f "$tmp_as"
  mv "$OUT_DIR/MarkdownConverter.app" "$APP_BUNDLE"

  echo "==> 组装资源（转换脚本 + 图标）"
  cp convert.py "$APP_BUNDLE/Contents/Resources/convert.py"
  cp icon/icon.icns "$APP_BUNDLE/Contents/Resources/icon.icns"

  echo "==> 修正 Info.plist（图标 / 应用名 / Bundle ID）"
  python3 - "$APP_BUNDLE" "$APP_NAME" "$BUNDLE_ID" <<'PY'
import plistlib, sys
bundle, name, bid = sys.argv[1:4]
p = bundle + "/Contents/Info.plist"
with open(p, "rb") as f:
    d = plistlib.load(f)
d["CFBundleIconFile"] = "icon"
d["CFBundleIconName"] = "icon"
d["CFBundleIdentifier"] = bid
d["CFBundleName"] = name
d["CFBundleDisplayName"] = name
with open(p, "wb") as f:
    plistlib.dump(d, f)
print("  Info.plist OK")
PY

  echo ""
  echo "✅ 构建完成（拖放小应用）：$APP_BUNDLE"
  echo "   把 PDF / Word / PPT / Excel 文件拖到图标上即可转换为 .md"
}

# ------------------------------------------------------------
# 分享菜单扩展（.appex）：访达里右键 → 分享 → Markdown 转换器
# ------------------------------------------------------------
build_share_extension() {
  echo "==> 编译分享扩展"
  local build_dir="build"
  local appex="$APP_BUNDLE/Contents/PlugIns/MarkdownConverterShare.appex"
  for arch in arm64 x86_64; do
    swiftc -O -swift-version 5 -parse-as-library -application-extension \
      -module-name MarkdownConverterShare \
      -target "$arch-apple-macos$MIN_MACOS" \
      -Xlinker -e -Xlinker _NSExtensionMain \
      share-extension/ShareViewController.swift -o "$build_dir/share-$arch"
  done

  mkdir -p "$appex/Contents/MacOS" "$appex/Contents/Resources"
  lipo -create "$build_dir/share-arm64" "$build_dir/share-x86_64" \
    -output "$appex/Contents/MacOS/MarkdownConverterShare"
  cp -R share-extension/Resources/*.lproj "$appex/Contents/Resources/"

  python3 - "$appex" "$BUNDLE_ID" "$MIN_MACOS" "$APP_VERSION" "$APP_BUILD" <<'PY'
import plistlib, sys
appex, bid, min_os, version, build = sys.argv[1:6]
d = {
    "CFBundleExecutable": "MarkdownConverterShare",
    "CFBundleIdentifier": bid + ".share",
    "CFBundleName": "Markdown Converter",
    "CFBundleDisplayName": "Markdown Converter",
    "CFBundlePackageType": "XPC!",
    "CFBundleInfoDictionaryVersion": "6.0",
    "CFBundleShortVersionString": version,
    "CFBundleVersion": build,
    "CFBundleDevelopmentRegion": "en",
    "CFBundleLocalizations": ["en", "zh-Hans", "zh-Hant"],
    "LSMinimumSystemVersion": min_os,
    "NSExtension": {
        "NSExtensionPointIdentifier": "com.apple.share-services",
        "NSExtensionPrincipalClass": "ShareViewController",
        "NSExtensionAttributes": {
            "NSExtensionActivationRule": {
                "NSExtensionActivationSupportsFileWithMaxCount": 200,
            },
        },
    },
}
with open(appex + "/Contents/Info.plist", "wb") as f:
    plistlib.dump(d, f)
print("  share Info.plist OK")
PY
}

# ------------------------------------------------------------
# 新版：Swift 图形界面（通用二进制 arm64 + x86_64）
# ------------------------------------------------------------
build_swift_app() {
  if ! command -v swiftc >/dev/null 2>&1 || ! command -v lipo >/dev/null 2>&1; then
    echo "错误：需要 Xcode Command Line Tools：xcode-select --install" >&2
    echo "      （或者运行 ./build.sh --droplet-only 只构建拖放小应用）" >&2
    exit 1
  fi

  if [ "$MODE" = "local" ]; then
    select_python
  fi

  echo "==> 编译 Swift（arm64 + x86_64）"
  local build_dir="build"
  rm -rf "$build_dir"
  mkdir -p "$build_dir"
  for arch in arm64 x86_64; do
    swiftc -O -swift-version 5 \
      -target "$arch-apple-macos$MIN_MACOS" \
      swift/*.swift -o "$build_dir/mc-$arch"
  done

  echo "==> 组装 .app"
  rm -rf "$APP_BUNDLE"
  mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
  lipo -create "$build_dir/mc-arm64" "$build_dir/mc-x86_64" \
    -output "$APP_BUNDLE/Contents/MacOS/MarkdownConverter"
  cp convert.py "$APP_BUNDLE/Contents/Resources/convert.py"
  cp icon/icon.icns "$APP_BUNDLE/Contents/Resources/icon.icns"
  # 界面语言跟随系统：en / zh-Hans / zh-Hant
  cp -R swift/Resources/*.lproj "$APP_BUNDLE/Contents/Resources/"

  if [ "$MODE" = "local" ] && [ "${PY_HAS_MARKITDOWN:-0}" = "1" ]; then
    echo "==> 写入 config.json（仅本地构建）"
    python3 - "$APP_BUNDLE/Contents/Resources/config.json" "$PY_BIN" <<'PY'
import json, sys
with open(sys.argv[1], "w", encoding="utf-8") as f:
    json.dump({"python": sys.argv[2]}, f, ensure_ascii=False)
PY
  fi

  echo "==> 生成 Info.plist（含文档类型，Finder 才允许把文件拖到图标上）"
  python3 - "$APP_BUNDLE" "$APP_NAME" "$BUNDLE_ID" "$MIN_MACOS" "$APP_VERSION" "$APP_BUILD" <<'PY'
import plistlib, sys
bundle, name, bid, min_os, version, build = sys.argv[1:7]
exts = ["pdf", "docx", "pptx", "xlsx", "xls", "html", "csv", "txt", "epub"]
d = {
    "CFBundleExecutable": "MarkdownConverter",
    "CFBundleDevelopmentRegion": "en",
    "CFBundleLocalizations": ["en", "zh-Hans", "zh-Hant"],
    "CFBundleIdentifier": bid,
    # 默认（回退）名称用英文；各语言的名称由 Resources/<lang>.lproj/InfoPlist.strings 提供
    "CFBundleName": "Markdown Converter",
    "CFBundleDisplayName": "Markdown Converter",
    "NSHumanReadableCopyright": "Copyright (c) 2026 im4saken. MIT License.",
    "CFBundlePackageType": "APPL",
    "CFBundleInfoDictionaryVersion": "6.0",
    "CFBundleShortVersionString": version,
    "CFBundleVersion": build,
    "CFBundleIconFile": "icon",
    "LSMinimumSystemVersion": min_os,
    "NSHighResolutionCapable": True,
    "NSPrincipalClass": "NSApplication",
    "CFBundleDocumentTypes": [
        {
            "CFBundleTypeName": "Documents",
            "CFBundleTypeRole": "Viewer",
            "LSHandlerRank": "Alternate",
            "CFBundleTypeExtensions": exts,
        },
        {
            "CFBundleTypeName": "Folder",
            "CFBundleTypeRole": "Viewer",
            "LSHandlerRank": "Alternate",
            "LSItemContentTypes": ["public.folder"],
        },
    ],
}
with open(bundle + "/Contents/Info.plist", "wb") as f:
    plistlib.dump(d, f)
print("  Info.plist OK")
PY

  build_share_extension

  echo "==> 临时签名（ad-hoc）"
  # 先签分享扩展（需要沙盒 entitlements），再签外层 app。
  # 不能用 --deep：它会重签扩展并丢掉 entitlements。
  codesign --force --sign - --entitlements share-extension/ShareExtension.entitlements \
    "$APP_BUNDLE/Contents/PlugIns/MarkdownConverterShare.appex"
  codesign --force --sign - "$APP_BUNDLE"

  if [ "$MODE" = "release" ]; then
    echo "==> 打包 zip"
    local zip="$OUT_DIR/Markdown-Converter-macOS-universal.zip"
    rm -f "$zip"
    ditto -c -k --keepParent "$APP_BUNDLE" "$zip"

    # macOS 27.2+ 给新文件打上受保护的 com.apple.provenance 扩展属性（xattr -c 清不掉），
    # ditto 会把它存成 AppleDouble 的 ._* 条目，解压后签名校验会报 "file added"。
    # 所以直接从 zip 里删掉这些条目（只删条目，内容和签名不受影响）。
    zip -q -d "$zip" '*/._*' '._*' '__MACOSX/*' >/dev/null 2>&1 || true

    echo "==> 校验 zip"
    if unzip -Z1 "$zip" | grep -E '(^|/)\._|^__MACOSX/' >/dev/null; then
      echo "❌ zip 里仍有 AppleDouble (._*) 条目：" >&2
      unzip -Z1 "$zip" | grep -E '(^|/)\._|^__MACOSX/' | head >&2
      exit 1
    fi
    local verify_dir
    verify_dir="$(mktemp -d)"
    unzip -q "$zip" -d "$verify_dir"
    local unzipped="$verify_dir/$(basename "$APP_BUNDLE")"
    for target in "$unzipped" "$unzipped"/Contents/PlugIns/*.appex; do
      if ! codesign --verify --deep --strict "$target" 2>"$verify_dir/err"; then
        echo "❌ 解压后的签名校验失败：$target" >&2
        cat "$verify_dir/err" >&2
        rm -rf "$verify_dir"
        exit 1
      fi
    done
    rm -rf "$verify_dir"
    echo "   zip 干净，签名校验通过"
    echo "   $zip"
  fi

  echo ""
  echo "✅ 构建完成：$APP_BUNDLE"
  echo "   双击打开窗口；也可以把文件拖到图标上自动转换"
  echo "   分享菜单：安装到 /Applications 并打开一次后，在 系统设置 → 隐私与安全性/登录项与扩展 → 分享 里勾选 Markdown Converter"
}

if [ "$MODE" = "droplet" ]; then
  build_droplet
else
  build_swift_app
fi
