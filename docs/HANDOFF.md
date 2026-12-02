# Handoff: what's left for v1.0-swift-ui

Written 2026-12-02. Everything below assumes you work on a Mac (the Swift app, the share extension and the release zip can only be built and tested there).

## Where things stand

- Repo: `im4saken/markdown-converter-macos` (fork of `unim1012-netizen/markdown-converter-macos`, kept as a fork on purpose; nothing is sent upstream unless you open a PR to it).
- Branch `main` has everything: Swift UI, Share extension, localization (en / zh-Hans / zh-Hant), max-files limit, Python/markitdown environment check, three READMEs, release notes draft, new icon, credits and copyright lines. Latest commit when this was written: `9889b2d` or later.
- Branch `swift-ui` is fully merged into `main` and can be deleted.
- Design, implementation details and the full test checklist: [PLAN-SWIFT-UI.md](PLAN-SWIFT-UI.md). Release text: [RELEASE_NOTES-v1.0-swift-ui.md](RELEASE_NOTES-v1.0-swift-ui.md).
- **The app does not bundle Python or markitdown.** This is stated in the READMEs, the release notes and the repo About box. Keep it that way unless you decide to build the optional bundled variant (see "Later").

Already verified on macOS 26 / Apple Silicon (zh-Hant system): build, universal binary, drop on icon (app closed/open), Chinese and spaced filenames, output identical to baseline, `--droplet-only`, requeue on re-drop, quit sheet, files-at-a-time limit and notices, Settings, automatic Python detection, gear button, zh-Hant UI.

## To do before cutting the release

1. **Update your Mac clone**: `git checkout main && git pull`, then `./build.sh`.
2. **Check the About panel** in zh-Hant and English (the fix `c73e41b` has not been confirmed). It should show the localized name, a localized credits block and the copyright line.
3. **Test the Finder Share menu** (the biggest unverified piece):
   - Open the app once from `/Applications`.
   - Enable it: System Settings → Privacy & Security → Extensions → Sharing (macOS 13+: Login Items & Extensions).
   - Finder → select files → Share → Markdown Converter. Try one file, several files, and a folder.
   - If it doesn't appear:
     ```bash
     pluginkit -a "/Applications/Markdown 转换器.app/Contents/PlugIns/MarkdownConverterShare.appex"
     pluginkit -e use -i com.local.markdown-converter.share
     log stream --predicate 'process == "pkd"'   # to see why it won't load
     ```
4. **Test the release build**:
   ```bash
   ./build.sh --release
   ```
   Unzip `dist/Markdown-Converter-macOS-universal.zip`, move the app to `/Applications`, confirm there is no `Contents/Resources/config.json`, open it, and go through the Gatekeeper step (System Settings → Privacy & Security → Open Anyway, or `xattr -dr com.apple.quarantine "/Applications/Markdown 转换器.app"`). Best done on a Mac (or user account) where markitdown is installed somewhere non-standard, to prove discovery works without a baked path.
5. **Edit the release notes**: in `docs/RELEASE_NOTES-v1.0-swift-ui.md`, delete or reword the bracketed line about the Share extension in "Known limitations", depending on step 3.
6. **Update the README status note** (all three READMEs, the blockquote starting `**Status**` / `**狀態**` / `**状态**`) and the status header in `PLAN-SWIFT-UI.md`: remove the "not yet verified" items you have now verified.
7. **Publish the release** (this makes it public):
   ```bash
   gh release create v1.0-swift-ui dist/Markdown-Converter-macOS-universal.zip \
     --repo im4saken/markdown-converter-macos \
     --title "v1.0-swift-ui" --notes-file docs/RELEASE_NOTES-v1.0-swift-ui.md
   ```
   Always pass `--repo`: in a fork, `gh` defaults to the upstream repo for some commands.
8. Optionally add the Releases URL to the repo's Website field, and link the release from the READMEs.

## Still untested (low risk, worth a quick try)

- Custom Python location in Settings with: a python executable, a venv folder (`~/.venvs/markitdown`), the `markitdown` command (`~/.local/bin/markitdown`), a folder with no Python, a Python older than 3.10, a Python without markitdown. Expect a clear message and nothing saved on failure.
- English and Simplified Chinese UI (force with `open -a "dist/Markdown 转换器.app" --args -AppleLanguages "(en)"`).
- A broken saved custom path: it must show the problem and must not silently fall back to automatic.

## Things still in Simplified Chinese (decide if you care)

- `main.applescript` droplet dialogs, `build.sh` progress messages, `convert.py` summary lines (`转换完成：成功…`, `[成功]`), and the app bundle name `Markdown 转换器.app` (Finder shows the localized name, but install commands use the Chinese folder name).
- `convert.py` text is compared byte for byte against the baseline in the checklist, so change it deliberately or leave it. Renaming the bundle to `Markdown Converter.app` means updating `APP_NAME` in `build.sh` and the paths in the READMEs.

## Housekeeping

- **Commit author**: commit `e3b78f7` on `main` is authored `Hermes <hermes@local>`. Fixing it requires a force-push of `main`; leaving it is fine.
- **Delete the merged branch** (optional): `git push origin --delete swift-ui`.
- **Fork status**: you can ask GitHub Support to detach the fork if you want full independence. Irreversible; no rush.
- **Icon**: artwork from Google Gemini; read its commercial-use terms yourself. The icon is credited in the READMEs. If the Dock or Finder shows an old icon, it's the icon cache (move the app or log out and in).
- **The Linux machine used for editing**: `gh` is logged in there with a plain-text token (`~/.config/gh/hosts.yml`); run `gh auth logout` when done. Its local git identity was set to `im4saken <280051114+im4saken@users.noreply.github.com>`.

## Later (not planned)

- **Bundled Python + markitdown** variant: sketched as `./build.sh --bundle-python`, Apple Silicon first, as a second release asset (for example `Markdown-Converter-macOS-arm64-bundled.zip`). Costs: roughly 200–400 MB per architecture, every binary must be signed, a third-party licenses file is required (audit markitdown's dependencies first), and markitdown is frozen at the build version. Notarization would then become much more worthwhile.
- Notarization (needs an Apple Developer account), pass the file list to Python through a temp file instead of argv, localize `convert.py` messages, Sparkle updates.

## Map of the code

| Path | What it is |
|---|---|
| `convert.py` | Conversion; `--stream` index-keyed protocol, `--outdir`, atomic no-overwrite writes |
| `swift/` | AppKit app: `AppDelegate`, `MainWindowController`, `DropZoneView`, `FileItem` (intake + limit), `Converter` (process + protocol), `Environment` (Python detection and custom location), `Settings` (limit + Python UI), `Strings` |
| `swift/Resources/*.lproj` | UI strings and localized app name (en / zh-Hans / zh-Hant) |
| `share-extension/` | Sandboxed Share extension; forwards files to the app with `NSWorkspace.open` |
| `build.sh` | `./build.sh` (local), `--release` (zip, no `config.json`), `--droplet-only` |
| `main.applescript` | Legacy droplet |
| `docs/` | Plan, release notes, this file |

## Decisions worth remembering

- Swift owns open events (icon drop, Open With, Share); there is no embedded droplet in the Swift app.
- Python is found at runtime; the last good result is remembered so later launches don't start Python; a failed check is retried (next launch, app activation, settings change).
- The files-at-a-time limit (default 10) counts waiting/converting/failed files; finished files free their slots. Rejected-file notices are carried into the summary line.
- To change UI text: edit `swift/Strings.swift` and all three `Localizable.strings`, keeping the English key identical.
- README changes must be made in all three language files.

## Picking this up with Claude

Useful prompts once you are on the Mac:

- "Read docs/HANDOFF.md and docs/PLAN-SWIFT-UI.md. I tested the Share menu and the release zip; here are the results: …. Update the status notes and release notes."
- "Build fails with this error: … fix it." (paste the `./build.sh` output)
