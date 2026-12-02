# Project Plan: Native Swift Frontend

> Status: implemented, awaiting manual testing on macOS (rev 2, after review). Baseline commit: `57439ad` (identical to upstream unim1012-netizen/markdown-converter-macos).
> Target repo: im4saken/markdown-converter-macos (this fork).

## 0. Changes in rev 2

| Topic | Rev 1 | Rev 2 |
|---|---|---|
| Drag onto icon | Embedded AppleScript droplet kept inside the bundle | **Swift owns open events** (`application(_:open:)`); embedded droplet and §4.4 removed |
| Python path | `config.json` baked from the build machine | **Runtime discovery** + user override; `config.json` is optional |
| Architectures | arm64 only | **Universal** (arm64 + x86_64) via `lipo` |
| Streaming protocol | path as match key | **Index as match key** (avoids NFC/NFD mismatch) |
| Process handling | stdout only; "just termination()" on quit | stdout **and** stderr drained; `terminate()` on quit; atomic writes |
| Verification | `git diff` for output equality | Run baseline vs new `convert.py`, `diff` outputs |

## 1. Background & Current State

The existing app is an "AppleScript droplet + Python" combination:

| File | Role |
|---|---|
| `main.applescript` | Drag-and-drop entry point. `on run` shows usage instructions; `on open` runs `__PYTHON_PATH__ convert.py <files>` via `do shell script`, then pops a summary dialog |
| `convert.py` | Core conversion logic. Built on `markitdown` (MarkItDown class), converts each file to a same-named `.md`, auto-suffixes `_1/_2` on name collisions (never overwrites), prints a summary at the end |
| `build.sh` | Picks Python (`$PYTHON` → `~/.venvs/markitdown` → PATH python3) → `pip install --user` if markitdown missing → osacompile compiles the droplet (sed-replaces `__PYTHON_PATH__`) → assembles the .app → plistlib fixes Info.plist |
| `icon/` | icon_1024.png + icon.icns |

**Pain point**: the only interaction is dragging onto the icon — no visible UI (no file list, no per-file progress, no output-location choice, no feedback during the slow first run).

## 2. Goals / Non-Goals

**Goals**
- Double-click the app → native Swift window: drop zone + file list (per-file status) + output-location picker + start button
- Dragging files onto the icon (or "Open With") still works: the files are added to the window list and converted (auto-start, see 4.2)
- Python backend keeps using an existing markitdown environment — **no new Python dependencies**
- Build output is a single universal .app; publish to GitHub Releases

**Non-goals** (this iteration)
- SwiftUI / third-party Swift libraries / Sparkle auto-update
- Bundling a Python runtime or auto-installing markitdown (the UI only explains how)
- Notarization (needs a paid Developer ID); ad-hoc signing only
- Conversion-quality improvements (markitdown's job)
- Windows / Linux

## 3. Architecture

```
Markdown Converter.app/Contents/
├── MacOS/
│   └── MarkdownConverter    # universal Swift binary (CFBundleExecutable; receives double-click AND file drops)
├── Resources/
│   ├── convert.py           # core conversion (gains --stream / --outdir)
│   ├── config.json          # OPTIONAL {"python": "<abs path>"}; written only for local builds
│   └── icon.icns
└── Info.plist               # CFBundleExecutable=MarkdownConverter + CFBundleDocumentTypes (so Finder accepts drops)
```

Key points:
- **Swift is UI only**; all conversion logic stays in `convert.py`.
- **No embedded droplet.** Finder delivers drops to `CFBundleExecutable`, so a second AppleScript executable inside the bundle would never see them (and launching a bare binary with `open` opens Terminal). Swift handles drops itself.
- **Legacy droplet** (`main.applescript`) stays in the repo and is still built by `./build.sh --droplet-only` as a separate, Xcode-free app for users without Command Line Tools. Its behavior is unchanged.
- **Python resolution** happens at runtime (4.2), not at build time, so a Release built on one machine works on another.

## 4. File Change Specs

### 4.1 `convert.py` (modify, backward compatible)

Add two optional arguments:

- `--stream`: emit the per-file protocol lines (see 4.3), each flushed immediately
- `--outdir DIR`: write `.md` files into DIR (collision protection applies within DIR); default remains next to the source file

Also:
- Write output to a temp file in the destination dir, then `os.replace` / rename, so a killed run never leaves a half-written `.md`.
- Create **one** `MarkItDown` instance per batch.
- Without `--stream`, stdout must be **byte-identical** to today's (the legacy droplet depends on the summary format).
- `convert_one()` returns `(status, msg, outpath_or_error)`; existing summary printing keeps using `msg`.

### 4.2 Swift sources (new, `swift/*.swift`, AppKit + Foundation only)

Split into small files, compiled together by `swiftc swift/*.swift`:

| File | Content |
|---|---|
| `main.swift` | Manual bootstrap: `NSApplication.shared`, `.regular` activation policy, delegate, `app.run()` |
| `AppDelegate.swift` | Window creation, `application(_:open:)` / `application(_:openFile:)`, quit handling |
| `MainWindowController.swift` | Layout, table, buttons, output-location popup |
| `DropZoneView.swift` | Custom NSView drop target |
| `Converter.swift` | Python discovery, `Process` launch, protocol parser |
| `FileItem.swift` | Model |

**Window**: title "Markdown Converter", ~640×520, resizable, standard traffic lights.

**Layout (top to bottom)**
1. Drop zone: dashed border + hint "Drag PDF / Word / PPT / Excel files or folders here, or use the button"; accepts `fileURL` pasteboard type (files **and directories**)
2. "Add Files…" button: NSOpenPanel, multiple selection, directories allowed
3. File list: NSTableView, columns file name / status. `FileItem { url; status: Waiting | Converting | Done(outputURL) | Failed(String) }`
4. Output row: popup `Next to source files (default)` / `Custom folder…` (reveals path label + "Choose…")
5. "Start Conversion" (enabled when list non-empty and idle), "Clear List"; status bar for summary and ignored-file counts

**File intake rules**
- Extension whitelist `pdf docx pptx xlsx xls html csv txt epub` (case-insensitive). Others are ignored and counted in the status bar.
- Directories (dropped or chosen) are walked recursively; only whitelisted files are collected.
- De-duplicate on standardized path (same file added twice appears once).
- With a custom output folder, results are **flattened** into that folder; collisions are resolved by the existing `_1/_2` suffixing.

**Opening via icon / Open With**
- `application(_:open:)` adds the files to the list (same intake rules) and **auto-starts** conversion, matching the old drag-onto-icon behavior. If a run is in progress, the files are queued into the list and a new run starts when the current one ends.

**Python resolution** (first candidate that exists and passes `python -c "import markitdown"` wins):
1. User override saved in `UserDefaults` (via "Choose Python…")
2. `Resources/config.json` → `python` (present only in local builds)
3. `~/.venvs/markitdown/bin/python`
4. `~/.local/pipx/venvs/markitdown/bin/python`
5. `~/Library/Application Support/pipx/venvs/markitdown/bin/python`, `~/.local/share/uv/tools/markitdown/bin/python`
6. `/opt/homebrew/bin/python3`, `/usr/local/bin/python3` (`/usr/bin/python3` is deliberately **not** probed: without Command Line Tools it triggers the install-CLT popup)

If none works: error dialog with the hint `pipx install "markitdown[pdf,docx,pptx,xlsx]"` and a "Choose Python…" button. GUI apps do not inherit the shell `PATH`, so no `python3` lookup via `PATH`.

**Process handling**
- Launch: `<python> <bundle>/Contents/Resources/convert.py --stream [--outdir DIR] -- <abs paths...>`
- Environment: `PYTHONUNBUFFERED=1`, `PYTHONIOENCODING=utf-8`
- Read **stdout** line by line on a background queue and parse protocol lines; read **stderr** on a second queue into a log buffer. Never leave a pipe unread (pipe-buffer deadlock). Show the stderr tail in the error text if the process exits non-zero with unfinished rows.
- UI updates only through `DispatchQueue.main.async`.
- While running: Start disabled; rows show "Converting…". On exit: summary "X succeeded / Y failed"; failed rows highlighted with the error text. Any rows still pending after an abnormal exit are marked failed.
- **Quit while running**: confirm if a run is in progress; on confirm call `process.terminate()`. Because of the atomic writes in 4.1, no partial `.md` files remain.

**Build notes**: no SPM/Xcode project; `swiftc` directly. The window/Dock icon comes from the bundle's `icon.icns`.

### 4.3 Swift ↔ Python Streaming Protocol (stdout, tab-separated)

`convert.py` receives the paths in order; **the index is the match key** (not the path), because macOS stores many non-ASCII filenames in NFD and a round trip through Python can change the normalization.

```
start<TAB><index>                                   # begin file → UI "Converting…"
ok<TAB><index><TAB><output .md abs path>            # success → UI "✓ converted"
fail<TAB><index><TAB><error message>                # failure → UI "✗ failed"
```

Rules: flush after every line; replace `\t` and `\n` in error messages with spaces; the last line is today's summary line (`转换完成：成功 X 个，失败 Y 个`; in `--stream` mode only this first summary line is printed, not the per-file list; Swift ignores it).

### 4.4 ~~`main.applescript`~~ (removed in rev 2)

No change to `main.applescript`. It is no longer embedded; it is built only by `--droplet-only` (4.5).

### 4.5 `build.sh` (extend)

Flags: default builds the Swift app; `--droplet-only` builds the legacy droplet exactly as today.

Swift build steps:
1. Pre-flight: `swiftc` missing → print "Xcode Command Line Tools required (`xcode-select --install`), or run `./build.sh --droplet-only`" and exit 1.
2. Compile both slices, then merge:
   ```
   swiftc -O -target arm64-apple-macos12  swift/*.swift -o build/mc-arm64
   swiftc -O -target x86_64-apple-macos12 swift/*.swift -o build/mc-x86_64
   lipo -create build/mc-arm64 build/mc-x86_64 -output "$APP/Contents/MacOS/MarkdownConverter"
   ```
   (minimum OS is a decision for implementation; 12 is the proposal)
3. Assemble the bundle by hand (`Contents/{MacOS,Resources}`), copy `convert.py` and `icon.icns`. Generate `Info.plist` with `plistlib`: `CFBundleExecutable=MarkdownConverter`, bundle id/name/version, `CFBundleIconFile`, `CFBundleDocumentTypes` (the whitelist extensions plus folders) so Finder accepts drops on the icon.
4. `config.json` is written **only** with `--local` (default for developer builds, **off** for `--release`), containing the currently selected `$PY_BIN`.
5. `codesign --force --sign - "$APP"` (ad-hoc).
6. `--release` additionally zips to `dist/Markdown-Converter-macOS-universal.zip` (`ditto -c -k --keepParent`).

### 4.6 `README.md` (update)

- New "GUI" section (window flow, screenshot placeholder).
- Install: Xcode Command Line Tools needed to build; `--droplet-only` alternative.
- **First launch of a downloaded build**: the ad-hoc signed app is quarantined. Document the real steps for current macOS: System Settings → Privacy & Security → "Open Anyway", or `xattr -dr com.apple.quarantine "/Applications/Markdown Converter.app"`.
- Document how Python is found and how to override it ("Choose Python…").
- **Fix the clone/install URLs**: they still point at `unim1012-netizen/...`; change to this fork.
- Keep the drag-onto-icon instructions.

## 5. Verification Checklist (acceptance criteria)

1. `./build.sh` builds cleanly from scratch; `lipo -info` on the binary shows `x86_64 arm64`; after installing to /Applications:
   - double-click → window opens
   - drag files onto the icon → they appear in the list and convert automatically (regression of original behavior)
   - `./build.sh --droplet-only` still produces a working legacy droplet
2. One real file of each type (docx with headings/table, text-based pdf, pptx, xlsx), plus one file with a Chinese name and one with spaces:
   - Row status transitions are correct (waiting → converting → ✓/✗), including the non-ASCII name (index matching)
   - Output `.md` is identical to the baseline script's output: run baseline `convert.py` (from `57439ad`) and the new one on the same inputs and `diff -r` the results
   - "Custom folder" is honored; collision protection works there
3. Legacy path: new `convert.py` **without** `--stream` produces stdout byte-identical to the baseline (`diff` of captured stdout).
4. Error paths:
   - unsupported extension → ignored and counted
   - no working Python → dialog with correct text; "Choose Python…" fixes it
   - quit mid-run → process terminated, no partial `.md` left
   - a file that markitdown rejects → row shows ✗ with message, batch continues
5. Release build on machine A, installed on machine B with a different Python location → Python discovery finds it (no baked path).

## 6. Release Plan

1. Push to the fork's `main`.
2. GitHub Release:
   - tag `v1.0-swift-ui`
   - asset: `Markdown-Converter-macOS-universal.zip` from `./build.sh --release`
   - notes: universal (Apple Silicon + Intel), requires an existing markitdown install, not notarized (include the Open Anyway / `xattr` steps)
3. Add the Release download link to the README.

## 7. Risks & Notes

- **markitdown version**: the protocol is independent of markitdown API details (all via `convert.py`); any 0.1.x works.
- **Not notarized**: expect Gatekeeper friction for downloaded builds. Notarization is a follow-up if there is demand.
- **Python environments**: the legacy droplet still bakes `__PYTHON_PATH__` at build time (pre-existing behavior, unchanged).
- **Main-thread discipline**: all UI mutation on main; parsing/reading on background queues.
- Chinese/Unicode paths: pass POSIX paths as separate `Process` arguments (no shell string quoting); the legacy droplet keeps `quoted form of`.
