# v1.1-swift-ui — elapsed-time counter

Update to [v1.0-swift-ui](https://github.com/im4saken/markdown-converter-macos/releases/tag/v1.0-swift-ui).

> **Python and markitdown are not included.** Install them yourself first (Python 3.10+, e.g. `pipx install "markitdown[pdf,docx,pptx,xlsx]"`). The app finds them automatically or lets you point to them in Settings.

## What's new
- **Elapsed-time counter**: while files convert, the status bar shows the running time
  (`Converting…; Time: 12.3 s`). When the run ends the summary keeps the total
  (`Done: 3 succeeded, 0 failed; Time: 8.9 s`). Runs over a minute show as `1 min 05 s`.
- The counter keeps running while a dialog (such as the quit confirmation) is open.
- Localized in English, 繁體中文 and 简体中文.
- The app and the Share extension now report version 1.1 (build 2).
- **Cleaner release zip**: on macOS 27.2+ the build could put hidden `._*` files into the zip, which could make the unzipped app fail signature verification ("damaged"). The zip is now cleaned and verified at build time. If v1.0 gave you that error, use this version.

## Install
Same as v1.0: unzip, move the app to `/Applications`, open it once, and allow it in
System Settings → Privacy & Security → "Open Anyway" (not notarized).
To use the Share menu, enable it once under System Settings → Login Items & Extensions → Sharing.
See the [README](https://github.com/im4saken/markdown-converter-macos#readme).

---

## 繁體中文

> **本應用程式不包含 Python 與 markitdown**，請先自行安裝（Python 3.10+，例如 `pipx install "markitdown[pdf,docx,pptx,xlsx]"`）。

- **耗時顯示**：轉換時狀態列即時顯示已耗時間（`正在轉換…；耗時：12.3 s`），完成後摘要列顯示總耗時（`完成：成功 3 個，失敗 0 個；耗時：8.9 s`）。超過一分鐘會顯示為 `1 min 05 s`。
- 開著對話框（例如結束確認）時，計時也不會暫停。
- 介面支援 English、繁體中文、简体中文。
- App 與分享擴充功能的版本號更新為 1.1（build 2）。
- **更乾淨的發佈壓縮檔**：在 macOS 27.2 以上建置時，zip 可能混入隱藏的 `._*` 檔，導致解壓後的 App 簽章驗證失敗（顯示「已損毀」）。現在建置時會自動清除並驗證。若 v1.0 遇到此問題，請改用本版本。

安裝方式與 v1.0 相同：解壓縮後放到「應用程式」，首次開啟需在「系統設定 → 隱私權與安全性」按「仍要打開」（未經 Apple 公證）。分享選單需在「系統設定 → 登入項目與擴充功能 → 分享」啟用一次。
