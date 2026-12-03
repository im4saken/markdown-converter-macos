# Markdown 轉換器 · macOS 文件轉換小工具

[English](README.md) · **繁體中文** · [简体中文](README.zh-Hans.md)

把 PDF、Word、PPT、Excel、HTML 等檔案轉換成同名的 Markdown（`.md`）檔案。三種用法：

- **圖形介面**：按兩下開啟視窗，拖入檔案或資料夾，逐一顯示每個檔案的進度，可選擇輸出位置
- **拖到圖示上 / Finder「分享」選單**：不用先開視窗，檔案會自動加入並開始轉換
- **舊版拖放小應用程式**（AppleScript droplet）：不需要 Xcode，行為維持原樣

以 Microsoft 開源的 [markitdown](https://github.com/microsoft/markitdown) 為基礎，Swift（AppKit）介面搭配 Python 轉換腳本，不需要開啟終端機。

> ⚠️ **本應用程式不包含 Python 與 markitdown。** 它會呼叫你 Mac 上已安裝 markitdown 的 Python 3.10+。最簡單的安裝方式：`pipx install "markitdown[pdf,docx,pptx,xlsx]"`。如果找不到，應用程式會在啟動時與「設定」中提示。詳見 [markitdown / Python 環境](#markitdown--python-環境)。

> **狀態**：Swift 圖形介面已在 macOS 26 / Apple 晶片（系統語言為繁體中文）上手動測試通過：建置、拖到圖示、中文與含空格的檔名、檔案數上限、重新加入、結束確認、設定面板、Python 環境自動偵測、在地化。另已驗證：Finder「分享」選單實機效果（需先在系統設定中啟用一次）、`./build.sh --release` 打包、自訂 Python 位置與英文介面。**尚未檢查**：简体中文介面與「關於」面板的外觀。設計與測試清單見 [docs/PLAN-SWIFT-UI.md](docs/PLAN-SWIFT-UI.md)。

## 功能

- 支援 PDF / DOCX / PPTX / XLSX / XLS / HTML / CSV / TXT / EPUB
- 轉換結果與來源檔案同名（`.md`），預設存放在原檔案旁邊，也可以選擇統一的輸出資料夾
- 同名檔案會自動加上 `_1`、`_2` 後綴，**不會覆蓋既有檔案**；寫入過程中被中止也不會留下寫到一半的檔案
- 一次可處理多個檔案或整個資料夾（遞迴），每個檔案各自顯示：等待中 / 轉換中 / ✓ / ✗
- 「設定」中可限制一次最多處理的檔案數（預設 10），超出時會顯示橘色警告
- 可透過 Finder「分享」選單、拖到圖示上、「打開方式」直接傳送檔案
- 轉換時狀態列即時顯示已耗時間，完成後摘要列顯示總耗時（例如 `完成：成功 3 個，失敗 0 個；耗時：8.9 s`）
- 介面語言跟隨系統：繁體中文 / English / 简体中文
- 通用二進位檔（Apple 晶片 + Intel）

## 預覽

![主視窗介面](docs/screenshot.png)

## 環境需求

- macOS 12 或更新版本
- **Python 3.10+，並已安裝 markitdown。這兩者需要自行安裝，並未隨應用程式一起提供**（見下方）
- 建置 Swift 圖形介面版需要 Xcode Command Line Tools：`xcode-select --install`
  （沒有的話，可以用 `./build.sh --droplet-only` 只建置舊版拖放小應用程式）

## 🚀 一行指令安裝

**開啟「終端機」（按 `Command + 空白鍵`，輸入「終端機」），把下面整段複製貼上，按下 Return 即可自動完成安裝：**

```bash
git clone https://github.com/im4saken/markdown-converter-macos.git && cd markdown-converter-macos && ./build.sh && cp -R "dist/Markdown 转换器.app" /Applications/
```

安裝完成後：

1. 開啟「應用程式」（`Command + Shift + A`），找到 **Markdown 轉換器**
2. 按兩下開啟視窗，或把要轉換的 PDF / Word / PPT / Excel 檔案**直接拖到圖示上**後放開
3. 轉換好的同名 `.md` 檔案會自動出現在原檔案旁邊（或你選擇的輸出資料夾）

> 建置時如果本機 Python 還沒有 `markitdown`，`build.sh` 會自動安裝（包含 PDF / Word / PPT / Excel 支援），需要 1–3 分鐘，請耐心等候。
> 如果自動安裝失敗（Homebrew / 系統 Python 通常禁止 `pip --user`），Swift 版仍會繼續建置：應用程式執行時會自己尋找 pipx / venv 裡的 markitdown。建議先執行 `pipx install "markitdown[pdf,docx,pptx,xlsx]"`；也可以用 `PYTHON=<已安裝 markitdown 的 python> ./build.sh` 指定。舊版 `--droplet-only` 需要把路徑寫死，所以安裝失敗時會直接報錯。
> 建置 Swift 版本需要 Xcode Command Line Tools；沒有的話請見下方的 `--droplet-only`。

## 建置說明（分步）

上面的一行指令等同於：

```bash
git clone https://github.com/im4saken/markdown-converter-macos.git
cd markdown-converter-macos
./build.sh
cp -R "dist/Markdown 转换器.app" /Applications/
```

`build.sh` 的用法：

| 指令 | 結果 |
|---|---|
| `./build.sh` | 建置 Swift 圖形介面版（本機建置：檢查／安裝 markitdown，並把目前的 Python 路徑寫入 `config.json`） |
| `./build.sh --release` | 同上，但不寫入 `config.json`（可在其他電腦上使用），並打包 `dist/Markdown-Converter-macOS-universal.zip` |
| `./build.sh --droplet-only` | 只建置舊版 AppleScript 拖放小應用程式，不需要 Xcode |

Swift 版本的建置步驟：分別編譯 arm64 與 x86_64 並用 `lipo` 合併 → 編譯分享擴充功能 → 組裝 `.app`（腳本、圖示、各語言文字）→ 產生 `Info.plist` → 臨時（ad-hoc）簽署。產物在 `dist/Markdown 转换器.app`（Finder 會顯示在地化後的應用程式名稱）。

## 舊版拖放小應用程式的手動建置（選用）

```bash
# 1. 安裝相依套件
python3 -m pip install --user "markitdown[pdf,docx,pptx,xlsx]"

# 2. 編譯應用程式（把 __PYTHON_PATH__ 換成你的 python 路徑）
sed "s|__PYTHON_PATH__|$(which python3)|" main.applescript > /tmp/main.applescript
osacompile -o /tmp/MarkdownConverter.app /tmp/main.applescript

# 3. 組裝
cp convert.py /tmp/MarkdownConverter.app/Contents/Resources/
cp icon/icon.icns /tmp/MarkdownConverter.app/Contents/Resources/
```

## 圖形介面用法

介面語言跟隨系統設定（繁體中文 / English / 简体中文）；文字在 `swift/Strings.swift` 與 `swift/Resources/*.lproj/` 中，要新增語言只需再加一個 `.lproj` 資料夾，並在 `build.sh` 的 `CFBundleLocalizations` 中登記。

1. 按兩下 **Markdown 轉換器** 開啟視窗（右上角的齒輪 ⚙︎ 是「設定」入口，快速鍵 `⌘,`）
2. 把檔案或資料夾拖進虛線框，或按「加入檔案…」（資料夾會遞迴收集支援的檔案）
3. 需要的話，在底部選擇輸出位置（預設存放在原檔案旁邊；自訂資料夾時，所有結果都放在同一個資料夾，重名會自動加上 `_1`、`_2`）
4. 按「開始轉換」，每個檔案會依序顯示 等待中 → 轉換中 → ✓ / ✗；按兩下已轉換的列可在 Finder 中顯示結果。已轉換或失敗的檔案再次加入時會重新排隊（例如 `.md` 被刪掉了），仍在等待的重複檔案會被忽略
5. 也可以直接把檔案拖到應用程式圖示上（或使用「打開方式」）：檔案會加入清單並**自動開始轉換**

### 分享選單（Share Sheet）

不用先開啟應用程式：在 Finder 中選取檔案 →「分享」（或按右鍵 → 分享）→ **Markdown 轉換器**，檔案會交給應用程式並自動開始轉換。

- 把應用程式放到 `/Applications` 並開啟一次，系統才會發現這個分享擴充功能
- 第一次需要手動啟用：**系統設定 → 隱私權與安全性 → 擴充功能 → 分享**（macOS 13+ 在 **登入項目與擴充功能** 裡），勾選 Markdown 轉換器
- 沒有出現在選單裡？在終端機執行：
  ```bash
  pluginkit -a "/Applications/Markdown 转换器.app/Contents/PlugIns/MarkdownConverterShare.appex"
  pluginkit -e use -i com.local.markdown-converter.share
  ```
- 分享時出現「無法打開指定的文件或 URL」？通常是直接覆蓋安裝的 App 之後，系統裡的登記資料過期了。重新登記即可：
  ```bash
  /System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Support/lsregister -f "/Applications/Markdown 转换器.app"
  ```
  （想看轉交失敗的原因：`log show --last 5m --predicate 'subsystem == "com.local.markdown-converter.share"'`）
- 擴充功能只負責轉交檔案，轉換仍由主應用程式完成；不支援的格式（例如圖片、`.md`）會由擴充功能先過濾：分享面板會短暫顯示「已略過 N 個檔案：不支援的格式」，只把支援的檔案送進 App（系統不允許沙盒擴充功能把 App 未宣告的類型轉交給它）

### 一次最多處理的檔案數

在「設定…」（`⌘,`）中可以設定「一次最多處理的檔案數」（預設 10，範圍 1–1000）：

- 視窗中「加入檔案」按鈕旁會顯示 `待轉換：已有 / 上限`，達到上限時變成橘色
- 超出上限的檔案**不會加入清單**，底部狀態列會以橘色提示「有 N 個檔案未加入…」（這則提示會保留到該輪轉換的摘要列，例如 `完成：成功 10 個，失敗 0 個；有 2 個檔案未加入…`）。已轉換完成的檔案不佔名額，可以分幾輪處理
- 設定值超過 500 時，設定面板會提示「批次太大可能很慢，並佔用較多記憶體」

### markitdown / Python 環境

應用程式本身**不包含** markitdown，它會呼叫一個已經安裝 markitdown 的 Python（3.10+）。建議用 pipx 安裝：

```bash
pipx install "markitdown[pdf,docx,pptx,xlsx]"
```

- **啟動檢查**：視窗頂端一行會顯示目前的環境，例如 `✓ markitdown 0.1.x · Python 3.12.x · /路徑/python`。檢查在背景進行，不會拖慢啟動；**只有第一次（或上次檢查失敗、更改了設定、該 Python 被刪除時）才會真的啟動 Python 去檢查**，通過後會記住結果，之後啟動不再檢查。
- **找不到 / 無法使用**：頂端提示會變成橘色並出現「前往設定…」按鈕；此時仍可加入檔案，但「開始轉換」暫時無法使用，拖到圖示上的檔案會排隊，**環境修好後自動開始**。回到應用程式視窗時會自動重新檢查（例如剛在終端機裡安裝完）。
- **自動模式**依序尋找：建置時寫入的 `config.json`（僅本機建置）→ `~/.venvs/markitdown` → pipx / uv 的 markitdown 環境 → `/opt/homebrew/bin/python3` → `/usr/local/bin/python3`。
- **自訂位置**：在「設定…」中選「自訂位置：」→「選擇…」。可以選三種東西，應用程式會自己找出對應的 Python：
  1. python 可執行檔
  2. 虛擬環境資料夾（例如 `~/.venvs/markitdown`、pipx 的 `venvs/markitdown`）
  3. `markitdown` 指令本身（例如 `~/.local/bin/markitdown`，會讀取它的 `#!` 行）

  選擇後會立刻檢查（能執行、版本 ≥ 3.10、能 `import markitdown`），沒通過就不會儲存，並說明原因。自訂位置失效時，**不會默默退回**自動模式，而是提示你並讓你自行切換。
- 設定面板中還有「重新檢查」和「複製安裝指令」；應用程式選單中也有「選擇 Python…」「重新檢查 Python」。

### 首次開啟下載的版本

發行版使用臨時（ad-hoc）簽署，未經 Apple 公證，第一次開啟時會被 Gatekeeper 擋下：

- 開啟「系統設定 → 隱私權與安全性」，在底部按「仍要打開」（Open Anyway）；或者
- 在終端機執行：`xattr -dr com.apple.quarantine "/Applications/Markdown 转换器.app"`

## 拖放小應用程式（舊版）用法

1. 按兩下圖示會顯示使用說明
2. 把一個或多個檔案拖到圖示上後放開
3. 等待轉換完成，按「好」關閉結果視窗
4. 在原檔案旁邊找到同名的 `.md` 檔案

（舊版小應用程式本身的對話框仍是簡體中文。）

## 運作原理

| 層 | 技術 |
|---|---|
| 圖形介面 | Swift + AppKit（`swift/`，無第三方相依），負責視窗、拖放、設定、在地化 |
| 分享選單 | 沙盒分享擴充功能（`share-extension/`），只把檔案轉交給主應用程式 |
| 轉換腳本 | `convert.py`：重名保護、原子寫入、`--stream` 逐檔輸出協定、`--outdir` |
| 介面 ↔ 腳本 | 介面啟動 `convert.py --stream`，逐行讀取 `start / ok / fail`（以序號對應檔案） |
| 轉換引擎 | [microsoft/markitdown](https://github.com/microsoft/markitdown)（檔案類型辨識使用其內建的 magika） |
| 舊版入口 | AppleScript droplet（`main.applescript`，`--droplet-only`） |

## 專案結構

```
.
├── convert.py          # 核心轉換腳本（--stream / --outdir）
├── swift/              # Swift 圖形介面（AppKit，無第三方相依）
│   ├── main.swift, AppDelegate.swift, MainWindowController.swift
│   ├── DropZoneView.swift, FileItem.swift, Converter.swift
│   ├── Environment.swift  # Python / markitdown 偵測、自訂位置
│   ├── Settings.swift  # 設定（一次處理的檔案數、Python）與設定視窗
│   ├── Strings.swift   # 所有介面文字（NSLocalizedString）
│   └── Resources/      # en / zh-Hans / zh-Hant 的 .lproj
├── share-extension/    # 分享選單擴充功能（.appex）及其在地化、沙盒 entitlements
├── main.applescript    # 舊版拖放應用程式原始碼（AppleScript，--droplet-only）
├── docs/PLAN-SWIFT-UI.md  # 設計方案、實作狀態與測試清單
├── build.sh            # 建置腳本（--release / --droplet-only）
├── icon/
│   ├── icon_1024.png   # 圖示來源檔（1024px）
│   └── icon.icns       # 編譯後的 macOS 圖示
├── LICENSE
├── README.md           # English
├── README.zh-Hant.md   # 繁體中文
└── README.zh-Hans.md   # 简体中文
```

## 致謝

- 基於 [unim1012-netizen/markdown-converter-macos](https://github.com/unim1012-netizen/markdown-converter-macos)（MIT）。轉換引擎：[microsoft/markitdown](https://github.com/microsoft/markitdown)（MIT）。
- App 圖示：原始圖像由 Google Gemini 生成（2026）；以 Pillow 套用圖示形狀並封裝。

## 授權

[MIT](LICENSE)
