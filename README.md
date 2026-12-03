# Markdown Converter · document-to-Markdown for macOS

**English** · [繁體中文](README.zh-Hant.md) · [简体中文](README.zh-Hans.md)

Convert PDF, Word, PowerPoint, Excel, HTML and more into same-named Markdown (`.md`) files. Three ways to use it:

- **Native window**: double-click the app, drop files or folders in, watch per-file progress, pick where the output goes
- **Drop on the icon / Finder Share menu**: no need to open the window first; files are added and converted automatically
- **Legacy drag-and-drop app** (AppleScript droplet): no Xcode needed, behaves exactly as before

Built on Microsoft's open-source [markitdown](https://github.com/microsoft/markitdown): a Swift (AppKit) front-end plus a Python conversion script. No Terminal needed to use it.

> ⚠️ **Python and markitdown are NOT included in this app.** It calls a Python 3.10+ on your Mac that already has markitdown installed. The easiest way: `pipx install "markitdown[pdf,docx,pptx,xlsx]"`. If none is found, the app says so at launch and in Settings. Details: [markitdown / Python environment](#markitdown--python-environment).

> **Status**: the Swift app has been tested by hand on macOS 26 / Apple Silicon (system language Traditional Chinese): build, drop on icon, Chinese and spaced filenames, file limit, re-adding files, quit confirmation, Settings window, automatic Python detection, localization. Also verified: the live Finder Share menu (enable it once in System Settings), the `./build.sh --release` zip, custom Python locations and the English UI. **Not yet checked**: the Simplified Chinese UI and the About panel's visual rendering. Design and test checklist: [docs/PLAN-SWIFT-UI.md](docs/PLAN-SWIFT-UI.md).

## Features

- PDF / DOCX / PPTX / XLSX / XLS / HTML / CSV / TXT / EPUB
- Output has the same name as the source (`.md`); saved next to the source by default, or into one folder you choose
- Name collisions get `_1`, `_2` suffixes: **existing files are never overwritten**, and an interrupted run never leaves a half-written file
- Several files or whole folders at once (recursive), each with its own status: waiting / converting / ✓ / ✗
- Settings can cap how many files are processed at a time (default 10), with an orange warning when exceeded
- Send files from the Finder Share menu, by dropping on the icon, or with "Open With"
- A live elapsed-time counter while converting; the summary line shows the total time (e.g. `Done: 3 succeeded, 0 failed; Time: 8.9 s`)
- UI language follows the system: English / 繁體中文 / 简体中文
- Universal binary (Apple Silicon + Intel)

## Preview

![Markdown Converter window](docs/screenshot.png)

## Requirements

- macOS 12 or later
- **Python 3.10+ with markitdown installed. You install these yourself; they are not bundled with the app** (see below)
- Building the Swift app needs the Xcode Command Line Tools: `xcode-select --install`
  (without them you can still build the legacy droplet with `./build.sh --droplet-only`)

## 🚀 One-line install

**Open Terminal (press `Command + Space`, type "Terminal"), paste the whole block below and press Return:**

```bash
git clone https://github.com/im4saken/markdown-converter-macos.git && cd markdown-converter-macos && ./build.sh && cp -R "dist/Markdown 转换器.app" /Applications/
```

Afterwards:

1. Open Applications (`Command + Shift + A`) and find the app (it appears as **Markdown Converter** in an English system)
2. Double-click to open the window, or **drop PDF / Word / PPT / Excel files straight onto the icon**
3. The same-named `.md` files appear next to the originals (or in the output folder you chose)

> If your Python does not have `markitdown` yet, `build.sh` installs it (with PDF / Word / PPT / Excel support). This can take 1–3 minutes.
> If the automatic install fails (Homebrew and system Pythons usually refuse `pip --user`), the Swift app is still built: it looks for markitdown in pipx / venv environments at runtime. Preferably run `pipx install "markitdown[pdf,docx,pptx,xlsx]"` first, or point the build at a ready Python with `PYTHON=<python with markitdown> ./build.sh`. The legacy `--droplet-only` build bakes the Python path in, so it stops with an error if the install fails.
> The Swift build needs the Xcode Command Line Tools; otherwise see `--droplet-only` below.

## Build options

The one-liner above is equivalent to:

```bash
git clone https://github.com/im4saken/markdown-converter-macos.git
cd markdown-converter-macos
./build.sh
cp -R "dist/Markdown 转换器.app" /Applications/
```

`build.sh` usage:

| Command | Result |
|---|---|
| `./build.sh` | Builds the Swift app (local build: checks/installs markitdown and writes the current Python path to `config.json`) |
| `./build.sh --release` | Same, but without `config.json` (so it works on other machines), and packages `dist/Markdown-Converter-macOS-universal.zip` |
| `./build.sh --droplet-only` | Builds only the legacy AppleScript droplet; no Xcode needed |

Swift build steps: compile arm64 and x86_64 and merge them with `lipo` → build the Share extension → assemble the `.app` (script, icon, translations) → generate `Info.plist` → ad-hoc code signing. The result is `dist/Markdown 转换器.app` (Finder shows the localized app name).

## Manual build of the legacy droplet (optional)

```bash
# 1. Install the dependency
python3 -m pip install --user "markitdown[pdf,docx,pptx,xlsx]"

# 2. Compile the app (replace __PYTHON_PATH__ with your python path)
sed "s|__PYTHON_PATH__|$(which python3)|" main.applescript > /tmp/main.applescript
osacompile -o /tmp/MarkdownConverter.app /tmp/main.applescript

# 3. Assemble
cp convert.py /tmp/MarkdownConverter.app/Contents/Resources/
cp icon/icon.icns /tmp/MarkdownConverter.app/Contents/Resources/
```

## Using the app

The UI language follows the system setting (English / 繁體中文 / 简体中文). Strings live in `swift/Strings.swift` and `swift/Resources/*.lproj/`; to add a language, add another `.lproj` folder and register it in `CFBundleLocalizations` in `build.sh`.

1. Double-click the app to open the window (the gear ⚙︎ at the top right opens Settings, shortcut `⌘,`)
2. Drop files or folders onto the dashed box, or click "Add Files…" (folders are searched recursively for supported types)
3. Optionally choose the output location at the bottom (default: next to each source file; with a custom folder every result goes into that one folder, and collisions get `_1`, `_2`)
4. Click "Start Conversion". Each file shows waiting → converting → ✓ / ✗; double-click a converted row to reveal it in Finder. A file that is already done or failed is requeued when you add it again (for example if its `.md` was deleted); duplicates that are still waiting are ignored
5. You can also drop files on the app icon (or use "Open With"): they are added to the list and **start converting automatically**

### Share menu

No need to open the app first: select files in Finder → Share (or right-click → Share) → **Markdown Converter**. The files are handed to the app and conversion starts automatically.

- Put the app in `/Applications` and open it once so the system discovers the Share extension
- The first time, enable it manually: **System Settings → Privacy & Security → Extensions → Sharing** (on macOS 13+ it is under **Login Items & Extensions**) and tick Markdown Converter
- Not in the menu? Run in Terminal:
  ```bash
  pluginkit -a "/Applications/Markdown 转换器.app/Contents/PlugIns/MarkdownConverterShare.appex"
  pluginkit -e use -i com.local.markdown-converter.share
  ```
- Share says the app "cannot open the specified file or URL"? This usually happens after you replaced the installed app in place: macOS has a stale registration. Re-register it:
  ```bash
  /System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Support/lsregister -f "/Applications/Markdown 转换器.app"
  ```
  (To see why a hand-off failed: `log show --last 5m --predicate 'subsystem == "com.local.markdown-converter.share"'`)
- The extension only passes files along; the main app does the conversion. Unsupported formats (for example images or `.md`) are filtered out by the extension: the Share sheet briefly shows "N file(s) skipped: unsupported type" and only the supported files are sent. (macOS refuses to hand undeclared types from the sandboxed extension to the app.)

### Files at a time

In Settings (`⌘,`) you can set "Maximum files at a time" (default 10, range 1–1000):

- Next to "Add Files…" the window shows `To convert: n / limit`; it turns orange at the limit
- Files beyond the limit are **not added**; the status bar shows an orange "N file(s) not added…" notice. That notice is kept in the summary line of the run, for example `Done: 10 succeeded, 0 failed; 2 file(s) not added…`. Files that already converted do not use a slot, so large jobs can run in rounds
- Above 500 the Settings window warns that large batches can be slow and use a lot of memory

### markitdown / Python environment

The app does **not** include markitdown. It calls a Python (3.10+) that already has it. The recommended install is with pipx:

```bash
pipx install "markitdown[pdf,docx,pptx,xlsx]"
```

- **Launch check**: a line at the top of the window shows the current environment, e.g. `✓ markitdown 0.1.x · Python 3.12.x · /path/to/python`. The check runs in the background and does not slow launch. **A Python process is only started the first time (or after a failed check, a settings change, or if that Python disappeared)**; after a pass the result is remembered and later launches skip the check.
- **Not found / unusable**: the line turns orange and a "Fix in Settings…" button appears. You can still add files, but "Start Conversion" is disabled; files dropped on the icon wait and **start automatically once the environment is fixed**. Coming back to the app window re-checks automatically (for example right after installing in Terminal).
- **Automatic mode** looks, in order, at: `config.json` written at build time (local builds only) → `~/.venvs/markitdown` → pipx / uv environments for markitdown → `/opt/homebrew/bin/python3` → `/usr/local/bin/python3`.
- **Custom location**: in Settings choose "Custom location:" → "Choose…". You may pick any of three things and the app works out the Python itself:
  1. a python executable
  2. a virtual-environment folder (such as `~/.venvs/markitdown` or pipx's `venvs/markitdown`)
  3. the `markitdown` command itself (such as `~/.local/bin/markitdown`; its `#!` line is read)

  The choice is checked immediately (must run, be Python 3.10+, and `import markitdown`); if it fails it is not saved and the reason is shown. If a custom location stops working, the app **does not silently fall back** to automatic mode; it tells you and lets you switch.
- Settings also has "Check Again" and "Copy Install Command"; the app menu has "Choose Python…" and "Check Python Again".

### First launch of a downloaded build

Release builds are ad-hoc signed and not notarized by Apple, so Gatekeeper blocks the first launch:

- Open **System Settings → Privacy & Security** and click "Open Anyway" at the bottom; or
- Run in Terminal: `xattr -dr com.apple.quarantine "/Applications/Markdown 转换器.app"`

## Legacy droplet usage

1. Double-click the icon to see the instructions
2. Drop one or more files onto the icon
3. Wait for the conversion to finish and click OK to close the result dialog
4. Find the same-named `.md` files next to the originals

(The droplet's own dialogs are still in Simplified Chinese.)

## How it works

| Layer | Technology |
|---|---|
| GUI | Swift + AppKit (`swift/`, no third-party dependencies): window, drag and drop, Settings, localization |
| Share menu | Sandboxed Share extension (`share-extension/`) that only hands files to the main app |
| Conversion script | `convert.py`: collision protection, atomic writes, the `--stream` per-file protocol, `--outdir` |
| GUI ↔ script | The GUI runs `convert.py --stream` and reads `start / ok / fail` lines (files matched by index) |
| Engine | [microsoft/markitdown](https://github.com/microsoft/markitdown) (file type detection via its built-in magika) |
| Legacy entry | AppleScript droplet (`main.applescript`, `--droplet-only`) |

## Project layout

```
.
├── convert.py          # core conversion script (--stream / --outdir)
├── swift/              # Swift GUI (AppKit, no third-party dependencies)
│   ├── main.swift, AppDelegate.swift, MainWindowController.swift
│   ├── DropZoneView.swift, FileItem.swift, Converter.swift
│   ├── Environment.swift  # Python/markitdown detection, custom location
│   ├── Settings.swift  # settings (files at a time, Python) and the Settings window
│   ├── Strings.swift   # all UI text (NSLocalizedString)
│   └── Resources/      # en / zh-Hans / zh-Hant .lproj folders
├── share-extension/    # Share menu extension (.appex), its translations and sandbox entitlements
├── main.applescript    # legacy droplet source (AppleScript, --droplet-only)
├── docs/PLAN-SWIFT-UI.md  # design, implementation status, test checklist
├── build.sh            # build script (--release / --droplet-only)
├── icon/
│   ├── icon_1024.png   # icon source (1024 px)
│   └── icon.icns       # compiled macOS icon
├── LICENSE
├── README.md           # English
├── README.zh-Hant.md   # 繁體中文
└── README.zh-Hans.md   # 简体中文
```

## Credits

- Based on [unim1012-netizen/markdown-converter-macos](https://github.com/unim1012-netizen/markdown-converter-macos) (MIT). Conversion engine: [microsoft/markitdown](https://github.com/microsoft/markitdown) (MIT).
- App icon: artwork generated with Google Gemini (2026); shaped and packaged with Pillow.

## License

[MIT](LICENSE)
