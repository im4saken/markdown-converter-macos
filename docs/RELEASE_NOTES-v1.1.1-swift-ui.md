# v1.1.1-swift-ui — Share menu fixes

Bug-fix update to [v1.1-swift-ui](https://github.com/im4saken/markdown-converter-macos/releases/tag/v1.1-swift-ui).

> **Python and markitdown are not included.** Install them yourself first (Python 3.10+, e.g. `pipx install "markitdown[pdf,docx,pptx,xlsx]"`). The app finds them automatically or lets you point to them in Settings.

## Fixed
- **Share menu with unsupported files** (images, `.md`, …): sharing them used to end in a system alert,
  "The application can't open the specified file or URL". The Share extension now skips unsupported
  types, shows "N file(s) skipped: unsupported type" for a moment, and sends only the supported files.
- **Share hand-off hardening**: the extension declares access to the shared files before handing them
  over, and logs the reason when a hand-off fails.
- **Troubleshooting**: if Share says the app cannot open the file after you replaced the installed app,
  re-register it with `lsregister -f` (command in the README).

Install and first-launch steps are unchanged from v1.0. The app and Share extension report version 1.1.1 (build 3).

---

## 繁體中文

> **本應用程式不包含 Python 與 markitdown**，請先自行安裝（Python 3.10+，例如 `pipx install "markitdown[pdf,docx,pptx,xlsx]"`）。

**修正**
- **分享選單遇到不支援的檔案**（圖片、`.md` 等）：以前會跳出系統提示「無法打開指定的文件或 URL」。現在擴充功能會先略過不支援的類型，短暫顯示「已略過 N 個檔案：不支援的格式」，只把支援的檔案送進 App。
- **轉交更穩定**：轉交前先宣告對分享檔案的存取權限，失敗時會記錄原因。
- **疑難排解**：覆蓋安裝 App 之後若分享仍提示無法打開，請用 `lsregister -f` 重新登記（指令見 README）。

安裝與首次開啟方式與 v1.0 相同。App 與分享擴充功能版本號為 1.1.1（build 3）。
