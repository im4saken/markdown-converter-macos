# v1.0-swift-ui — native window, Share menu, 3 languages

A native macOS front-end for converting documents to Markdown with
[markitdown](https://github.com/microsoft/markitdown).

> **Python and markitdown are not included.** Install them yourself first (Python 3.10+, e.g. `pipx install "markitdown[pdf,docx,pptx,xlsx]"`). The app finds them automatically or lets you point to them in Settings.

## What's new
- **Native window**: drop files or folders in, see per-file status (waiting / converting /
  ✓ / ✗), choose where output goes, double-click a result to reveal it in Finder.
- **Send files without opening the window**: drop on the app icon, use "Open With", or use
  Finder → Share → Markdown Converter. Files are added and converted automatically.
- **Several files or whole folders** at once (recursive). Existing files are never
  overwritten (`_1`, `_2` suffixes), and an interrupted run leaves no half-written `.md`.
- **Files-at-a-time limit** in Settings (⌘,), default 10, with a counter and warnings.
- **Python / markitdown check**: the window shows which Python is used; it finds common
  installs automatically (pipx, uv, venvs, Homebrew) or lets you point to a Python, a
  virtual-environment folder, or the `markitdown` command in Settings.
- **Languages follow the system**: English, 繁體中文, 简体中文.
- **Elapsed-time counter** while converting, with the total in the summary line.
- **Universal app**: Apple Silicon and Intel, macOS 12 or later.
- The original AppleScript drag-and-drop app is still available (`./build.sh --droplet-only`).

## Install
1. Download `Markdown-Converter-macOS-universal.zip`, unzip it, and drag the app to
   `/Applications`.
2. Install markitdown if you don't have it (Python 3.10+):
   `pipx install "markitdown[pdf,docx,pptx,xlsx]"`
3. First launch: the app is not notarized, so macOS blocks it. Either open
   **System Settings → Privacy & Security** and click **Open Anyway**, or run
   `xattr -dr com.apple.quarantine "/Applications/Markdown 转换器.app"`.
4. Optional, Share menu: open the app once, then enable it under
   **System Settings → Privacy & Security → Extensions → Sharing**
   (macOS 13+: **Login Items & Extensions**).

## Known limitations
- Not notarized (ad-hoc signed). Expect the Gatekeeper step above.
- The app does not bundle markitdown or Python; it uses the one you installed.
- The Share extension is ad-hoc signed: enable it once in System Settings (Login Items & Extensions → Sharing).
  If it still does not appear, use `pluginkit -a` / `pluginkit -e use` (see the README).
- The legacy droplet's own dialogs and the `convert.py` summary text are Simplified Chinese.

## Credits
Based on [unim1012-netizen/markdown-converter-macos](https://github.com/unim1012-netizen/markdown-converter-macos)
(MIT). Conversion engine: [microsoft/markitdown](https://github.com/microsoft/markitdown)
(MIT). App icon artwork generated with Google Gemini (2026); shaped and packaged with Pillow.

---

## 繁體中文

> **本應用程式不包含 Python 與 markitdown**，請先自行安裝（Python 3.10+，例如 `pipx install "markitdown[pdf,docx,pptx,xlsx]"`）。
- **原生視窗**：拖入檔案或資料夾，逐一顯示每個檔案的狀態，可選擇輸出位置。
- **不開視窗也能傳送檔案**：拖到圖示上、「打開方式」，或 Finder →「分享」→ Markdown 轉換器，
  檔案會自動加入並開始轉換。
- 可一次處理多個檔案或整個資料夾；不會覆蓋既有檔案；中途中止也不會留下寫到一半的檔案。
- 「設定」（⌘,）可限制一次最多處理的檔案數（預設 10），並有計數與警告。
- **Python / markitdown 檢查**：自動偵測常見安裝位置，也可在「設定」中指定 Python、虛擬環境資料夾或
  `markitdown` 指令。
- 介面語言跟隨系統：繁體中文、English、简体中文。
- **耗時顯示**：轉換時即時顯示已耗時間，完成後摘要列顯示總耗時。
- 通用版本（Apple 晶片與 Intel），需要 macOS 12 或更新版本。

**安裝**：下載並解壓縮 zip，把 App 拖到「應用程式」；先安裝 markitdown
（`pipx install "markitdown[pdf,docx,pptx,xlsx]"`）；首次開啟需在「系統設定 → 隱私權與安全性」按
「仍要打開」（Open Anyway），或執行 `xattr -dr com.apple.quarantine "/Applications/Markdown 转换器.app"`。
分享選單需先開啟 App 一次，再到「系統設定 → 擴充功能 → 分享」啟用。

**已知限制**：未經 Apple 公證；不內建 markitdown 與 Python；分享擴充功能使用臨時簽署，
需在系統設定啟用一次，必要時手動執行 `pluginkit`。
