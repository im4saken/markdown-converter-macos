# Project Plan: Native Swift Frontend

> **Status (rev 3): implemented and manually tested on macOS 26 / Apple Silicon (system language zh-Hant); ready to release.** (rev 3 + elapsed-time counter)
> Verified: clean compile, universal binary, ad-hoc signing; icon drops (app closed and open); Chinese/space filenames; output byte-identical to baseline; `--droplet-only`; Clear List; duplicate note; requeue on re-drop; quit confirmation sheet and idle quit; max-files limit and counter; over-limit notice kept in the summary; Settings window (limit + Python section); automatic Python detection; gear button; zh-Hant localization; a plain `./build.sh` with no environment set.
> Also verified since: elapsed-time counter (runs while a sheet is open; total in the summary), live Finder Share Sheet (one file, several, folder, unsupported ignored), `./build.sh --release` zip (no config.json, universal, codesign OK, runtime discovery without a baked path), all custom Python location variants and the broken-path behaviour, English UI.
> **Still unchecked**: 简体 UI, and visual-only items (About panel rendering, Share item appearance, Settings dialogs).
> Baseline commit: `57439ad` (identical to upstream unim1012-netizen/markdown-converter-macos). Target repo: im4saken/markdown-converter-macos (this fork).

## 0. History

| Rev | What changed |
|---|---|
| 1 | Initial plan: Swift window + embedded AppleScript droplet, baked Python path, arm64 only |
| 2 | After review: Swift owns open events (no embedded droplet), runtime Python discovery, universal binary, index-keyed protocol, drained stderr, atomic writes |
| 3 | Plan brought in line with the implementation. Added since rev 2: **localization** (en / zh-Hans / zh-Hant), **Share Sheet extension**, **max-files-at-a-time limit + Settings window**, split Swift sources, `build.sh` modes |

## 1. Background

The original app is an "AppleScript droplet + Python" combination:

| File | Role |
|---|---|
| `main.applescript` | Drag-and-drop entry point. `on run` shows usage; `on open` runs `__PYTHON_PATH__ convert.py <files>` via `do shell script`, then pops a summary dialog |
| `convert.py` | Core conversion with `markitdown`; same-named `.md`, `_1/_2` suffix on collision (never overwrites), summary at the end |
| `build.sh` | Picks Python, installs markitdown if missing, `osacompile`s the droplet, assembles the .app, fixes Info.plist |

**Pain points**: no visible UI (no file list, per-file progress, output-location choice, or feedback during the slow first run), and files can only be sent by dragging onto the icon.

## 2. Goals / Non-Goals

**Goals (all implemented, untested)**
- Double-click → native window: drop zone, file list with per-file status, output-location picker, start button
- Drop files/folders on the icon, "Open With", or Share Sheet → added to the list and converted automatically
- Multiple files and folders (recursive), with a configurable cap on files at a time
- UI language follows the system (English, 简体中文, 繁體中文)
- Python backend uses an existing markitdown environment; no new Python dependencies
- One universal (arm64 + x86_64) .app

**Non-goals**
- SwiftUI / third-party Swift libraries / Sparkle auto-update
- Bundling a Python runtime or auto-installing markitdown (the UI only explains how)
- Notarization (needs a paid Developer ID); ad-hoc signing only
- Conversion-quality improvements (markitdown's job)
- Parallel conversion (files convert one after another in one Python process)
- Windows / Linux

## 3. Architecture

```
Markdown 转换器.app/Contents/
├── MacOS/MarkdownConverter           # universal Swift binary (CFBundleExecutable; receives double-click AND open events)
├── PlugIns/
│   └── MarkdownConverterShare.appex/ # sandboxed Share Sheet extension (universal), forwards files to the app
├── Resources/
│   ├── convert.py                    # core conversion (--stream / --outdir)
│   ├── config.json                   # OPTIONAL {"python": "<abs path>"}; local builds only
│   ├── icon.icns
│   └── {en,zh-Hans,zh-Hant}.lproj/   # Localizable.strings, InfoPlist.strings
└── Info.plist                        # CFBundleDocumentTypes (extensions + public.folder), CFBundleLocalizations
```

Key points:
- **Swift is UI only**; all conversion logic stays in `convert.py`.
- **No embedded droplet.** Finder delivers drops to `CFBundleExecutable`, so Swift handles `application(_:open:)` itself. The legacy AppleScript droplet is built separately by `./build.sh --droplet-only`.
- **Python is resolved at runtime**, so a release built on one machine works on another.
- **The Share extension only forwards.** It is sandboxed (required for extensions) and hands file URLs to the unsandboxed main app via `NSWorkspace.open`, which then follows the same path as an icon drop.

## 4. Implementation

### 4.1 `convert.py` (done, tested with a stub)

`convert.py [--stream] [--outdir DIR] [--] FILE...`

- `--stream`: protocol lines on stdout (4.3), flushed per line. Stray output from libraries is redirected to stderr so stdout stays clean. Only the first summary line is printed afterwards.
- `--outdir DIR`: created if missing; collision suffixing (`_1`, `_2`) applies inside DIR.
- **Atomic, no-overwrite writes**: write `.<stem>.md.tmp-<pid>`, then `os.link` to the first free name (falls back to rename on filesystems without hard links). A killed run leaves no half-written `.md`.
- One `MarkItDown` instance per batch; `markitdown` is imported after stream setup.
- Without `--stream`, stdout is **byte-identical** to the baseline (verified by diff, including a collision, a non-ASCII filename, a failing file and a missing file). Not-a-file results use the fixed text `不是文件` (the droplet prints it; the Swift UI maps it to the current language).

### 4.2 Swift sources (`swift/*.swift`, AppKit + Foundation only, compiled together by `swiftc`)

| File | Content |
|---|---|
| `main.swift` | Manual bootstrap (`NSApplication.shared`, `.regular`, delegate, `run()`) |
| `AppDelegate.swift` | Window creation, main menu (About, Settings… ⌘, , Choose Python…, File > Add Files ⌘O, Window), `application(_:open:)` with pending queue until launch finishes, quit confirmation while running |
| `MainWindowController.swift` | Layout, table, buttons, output popup, counter, status bar, run orchestration |
| `DropZoneView.swift` | Dashed drop target for files and folders |
| `Environment.swift` | `PythonSettings` (auto/custom), `PythonLocator` (probe, discovery, selection → interpreter), `PythonEnvironment` (shared state + cache), `PythonChooser` (picker + validation) |
| `Converter.swift` | `ConversionRun` (`Process`, protocol parser) |
| `FileItem.swift` | `FileItem` model and `FileCollector` (whitelist, recursive folder walk) |
| `Settings.swift` | `AppSettings` (max files) and the Settings window (max files + Python location) |
| `Strings.swift` | All UI text through `NSLocalizedString` |

**Window**: ~640×520, resizable (min 520×420). Top to bottom: environment line (+ "Fix in Settings…" when needed) with a **gear button** at the top right that opens Settings (tooltip "Settings…  ⌘,"); drop zone; "Add Files…" + counter + "Clear List"; file table (file / status); output popup (+ path label + "Choose…" for a custom folder); status bar + "Start Conversion".

**File intake**
- Extension whitelist (case-insensitive): `pdf docx pptx xlsx xls html csv txt epub`. Others are ignored and counted in the status bar.
- Directories (dropped, chosen, or shared) are walked recursively; hidden files and package contents are skipped; symlinked folders are not followed.
- De-duplicated on the standardized path. Re-adding a file that is **done or failed** requeues it (e.g. its `.md` was deleted); a file that is waiting or in the current run is a duplicate and ignored. A requeued *done* file takes a slot under the limit; a failed one already holds one.
- Custom output folder: results are **flattened** into it; collisions are suffixed.

**Open events (icon drop, Open With, Share Sheet)**
- Files are added to the list (same intake and limit rules) and auto-start. If a run is in progress, they queue and start when it ends (new files only; earlier failures are not retried automatically).

**Python environment** (`Environment.swift`)

- *Probe*: run the candidate with a small script that prints the Python version and `markitdown`'s version (no `-I`, so `pip --user` packages are visible; 30 s timeout). A candidate is usable if it runs, is Python ≥ 3.10 and imports `markitdown`. Failures are classified (not runnable / too old / no markitdown) and shown to the user.
- *Modes* (`PythonSettings`): **Automatic** tries, in order, `Resources/config.json` (local builds only), `~/.venvs/markitdown/bin/python`, `~/.local/pipx/venvs/markitdown/bin/python`, `~/Library/Application Support/pipx/venvs/markitdown/bin/python`, `~/.local/share/uv/tools/markitdown/bin/python`, `/opt/homebrew/bin/python3`, `/usr/local/bin/python3`. If a Python is found but unusable, that reason is reported instead of a generic "not found". `/usr/bin/python3` is deliberately not probed (install-CLT popup). **Custom location** uses only the user's path and never silently falls back.
- *Custom selection* (`PythonChooser`): the picker (starts in the home folder, hidden files shown) accepts a python executable, a virtual-environment folder (`bin/python[3]`), or the `markitdown` command (symlinks resolved, `#!` line read; also handles pip's long-path `#!/bin/sh … exec "…python"` form; `#!/usr/bin/env python3` is rejected as ambiguous). The selection is probed first and saved only if it passes.
- *State* (`PythonEnvironment`, observed by the main window and Settings): `unknown / checking / ok / failed`. The last good result is persisted; **later launches reuse it without starting Python** (a first-launch-only check). A failed check is never remembered, so the next launch checks again. Changing settings forces a full check; returning to the app while in the failed state re-checks silently (e.g. after `pipx install`); a conversion start re-checks if the cached interpreter vanished.
- *UI*: a line at the top of the main window (`✓ markitdown X · Python Y · path`, or an orange problem plus "Fix in Settings…"). Start is disabled until the environment is OK; files can still be queued, and files sent via icon/Share Sheet **auto-start once the environment becomes OK**. Settings has an Automatic / Custom radio pair, "Choose…", "Check Again" and "Copy Install Command". App menu: "Choose Python…", "Check Python Again".

**Process handling**
- `<python> convert.py --stream [--outdir DIR] -- <abs paths…>` with `PYTHONUNBUFFERED=1`, `PYTHONIOENCODING=utf-8`, and `/opt/homebrew/bin:/usr/local/bin` prepended to `PATH`.
- stdout parsed line by line; stderr drained on its own handler (no pipe deadlock); finish fires only after stdout EOF, stderr EOF and process exit.
- Rows left unfinished after an abnormal exit are marked failed with the last stderr line.
- Quit while running: **non-blocking** confirmation (`.terminateLater` + sheet on the window, app activated first; `runModal` only if the window is already closed), then `terminate()`. If the run finishes while the confirmation is open, the quit proceeds automatically. Atomic writes leave no partial `.md`. (A blocking `runModal` was replaced after a test showed a quit sent via AppleScript could leave a hidden dialog and a lingering process.)
- Double-clicking a finished row reveals the output in Finder.

### 4.3 Streaming protocol (stdout, tab-separated)

The **index** into the argument list is the match key (not the path), because macOS often stores non-ASCII filenames as NFD and a round trip through Python can change normalization.

```
start<TAB><index>
ok<TAB><index><TAB><output .md absolute path>
fail<TAB><index><TAB><error message, single line, no tabs>
```

Final line: the summary (`转换完成：成功 X 个，失败 Y 个`); Swift ignores it.

### 4.4 Max files at a time and Settings

- Settings window (⌘,): number field + stepper, range **1–1000, default 10**, stored in `UserDefaults` (`MaxFilesPerBatch`). Above 500 an orange hint warns about slow/large batches.
- The limit counts files that are waiting, converting or failed. Successfully converted files do not use a slot, so large jobs can run in rounds without clearing the list.
- Counter next to "Add Files…": `To convert: n / limit`, orange at the limit.
- Files over the limit are **not added**; an orange status-bar message says how many and points to Settings. When the drop starts or happens during a run, the rejected/ignored counts are carried and folded into the running status and the final summary (e.g. `完成：成功 10 个，失败 0 个；有 2 个文件未加入…`), so the notice is not overwritten before it can be read. The counters reset after the summary (kept across chained runs) and on Clear List.
- If the limit is lowered after files are listed, nothing is removed; a run takes the first N and the summary says how many are still waiting.
- Side effect: bounds the command-line length passed to Python (macOS allows ~1 MB of arguments).

### 4.5 Localization

- Languages: English, 简体中文, 繁體中文, chosen by the system setting. Anything else falls back to English.
- `NSLocalizedString` keys are the English strings. Tables: `swift/Resources/<lang>.lproj/Localizable.strings` (main app) and `InfoPlist.strings` (localized app name). The extension has its own tables under `share-extension/Resources/`.
- Registered via `CFBundleLocalizations` in both Info.plists (this also localizes system panel buttons).
- To change text: edit `Strings.swift` and all three `Localizable.strings` files, keeping the English key identical. (They were generated once from a single table; the generator is not kept in the repo.)
- Known gap: `convert.py` messages (e.g. exception text from markitdown) are shown as-is.

### 4.6 Share Sheet extension (`share-extension/`)

- `ShareViewController.swift` (`NSViewController`, principal class `ShareViewController`): reads `public.file-url` attachments, opens them in the main app with `NSWorkspace.open(_:withApplicationAt:configuration:)` (app URL = three levels above the appex), then completes the request. Shows a short localized "Sending…" label.
- Info.plist: `NSExtensionPointIdentifier = com.apple.share-services`, activation rule `NSExtensionActivationSupportsFileWithMaxCount = 200` (any file; the app filters by type).
- Signed ad-hoc **with** `ShareExtension.entitlements` (`com.apple.security.app-sandbox`), before the outer app is signed (no `--deep`).
- Bundle id: `com.local.markdown-converter.share`.
- User steps: install to `/Applications`, open the app once, enable under System Settings > Extensions > Sharing; `pluginkit -a/-e use` if it does not appear.

### 4.7 `build.sh`

| Invocation | Result |
|---|---|
| `./build.sh` | Swift app, **local build**: selects Python and tries `pip install --user markitdown` if missing; a failed install (Homebrew/PEP 668) is only a **warning** (runtime discovery finds markitdown later) and `config.json` is then not written. Droplet mode keeps the failure fatal |
| `./build.sh --release` | Swift app without `config.json`, plus `dist/Markdown-Converter-macOS-universal.zip` (`ditto`) |
| `./build.sh --droplet-only` | Legacy AppleScript droplet, behavior unchanged, no Swift needed |

Swift build: requires `swiftc` and `lipo` (Xcode Command Line Tools). Compiles `swift/*.swift` for `arm64` and `x86_64` (`-target <arch>-apple-macos12.0`, `-swift-version 5`) and merges with `lipo`; builds the extension the same way (`-parse-as-library -application-extension -e _NSExtensionMain`); writes both Info.plists with `plistlib` (document types with `LSHandlerRank = Alternate` so the app does not become the default handler for `.txt`/`.html`/`.csv`); copies resources and `.lproj` folders; signs extension then app ad-hoc. Minimum macOS 12.0 (a decision made during implementation).

### 4.8 `README.md` (done)

Three language versions: `README.md` (English), `README.zh-Hant.md` (Traditional Chinese), `README.zh-Hans.md` (Simplified Chinese), cross-linked at the top; keep them in sync. Contents: GUI usage, Share Sheet steps, max-files setting, Python discovery order, Gatekeeper steps for downloaded builds, build flags, project structure, fork clone URLs.

## 5. Verification Checklist (to run on macOS)

1. **Build**: `./build.sh` completes; `lipo -info` on both the app binary and the appex binary shows `x86_64 arm64`; `./build.sh --droplet-only` still yields a working legacy droplet; `./build.sh --release` produces the zip and no `config.json`.
2. **Window**: double-click opens it; Chinese/Traditional/English match the system language (force with `open -a … --args -AppleLanguages "(en)"`).
3. **Conversion**: one real file of each type (docx with headings/table, text pdf, pptx, xlsx), plus a Chinese filename and one with spaces:
   - row transitions waiting → converting → ✓/✗ are correct (including non-ASCII names, i.e. index matching)
   - `.md` content equals the baseline `convert.py` output (`diff -r`)
   - custom output folder honored; collision suffixing works there
4. **Multiple files / folders**: several files at once; a nested folder (only supported types picked up, hidden files skipped, ignored count shown).
5. **Open events**: drop on the icon with the app closed and with it already open; "Open With"; folders on the icon.
6. **Share Sheet**: after enabling the extension, Finder > Share > Markdown Converter with one file, several files, and a folder converts automatically; confirm the extension loads at all with an ad-hoc signature.
7. **Limit**: default is 10; adding 15 files adds 10 and shows the orange warning; counter turns orange; converted files free their slots; lowering the limit below the list size runs the first N and reports the rest; Settings value persists across launches; value > 500 shows the hint.
8. **Python environment**: (a) fresh install with no markitdown → orange bar + "Fix in Settings…", Start disabled, icon-dropped files wait and auto-start after `pipx install` (return to the app to trigger the re-check); (b) second launch after a pass does not start Python (check with `ps`/Activity Monitor); (c) Custom location with each of: python executable, venv folder, `~/.local/bin/markitdown` shim, a folder with no Python, a Python < 3.10, a Python without markitdown → correct message and nothing saved on failure; (d) breaking a saved custom path shows the problem and does not fall back; (e) a release build on another machine finds Python without a baked path.
9. **Error paths**: unsupported extension ignored and counted; a file markitdown rejects shows ✗ and the batch continues; quit mid-run asks for confirmation, stops the run and leaves no partial `.md`.
10. **Legacy path**: `convert.py` without `--stream` is byte-identical to the baseline (already verified with a stub).

## 6. Release Plan

1. Test on a Mac, fix whatever the first build surfaces, merge `swift-ui` into `main`.
2. `./build.sh --release`, then a GitHub Release (tag `v1.0-swift-ui`) with `Markdown-Converter-macOS-universal.zip`. Notes: Apple Silicon and Intel, needs an existing markitdown install, not notarized (Open Anyway / `xattr` steps).
3. Add the Release link to the README.

## 7. Risks and Open Items

- **Added after the first test round, still unverified:** localization, Share Sheet extension (its link flags and signing are the least certain part), limit/Settings, requeue-on-redrop, non-blocking quit, Python environment check and custom location. The quit lingering issue was not reproduced reliably (conversions finish in under a second), so the fix is based on code analysis.
- **Share extension with ad-hoc signing** may not load on every macOS version; check `log stream --predicate 'process == "pkd"'`. A sandboxed extension launching the unsandboxed app with file URLs is assumed to work.
- **Not notarized**: Gatekeeper friction for downloaded builds; notarization is a follow-up.
- **Python environments**: the legacy droplet still bakes `__PYTHON_PATH__` at build time (pre-existing behavior).
- **Share extension activation** covers any file type (max 200 items); unsupported files are filtered by the app.
- **Existing saved setting**: a previously saved limit overrides the default of 10 (`defaults delete com.local.markdown-converter MaxFilesPerBatch` resets it).
- Possible follow-ups: pass the file list through a temp file instead of argv; localize `convert.py` messages; notarization; Sparkle updates.
