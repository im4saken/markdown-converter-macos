# Markdown 转换器 · macOS 文档转换小工具

[English](README.md) · [繁體中文](README.zh-Hant.md) · **简体中文**

把 PDF、Word、PPT、Excel、HTML 等文件转换成同名的 Markdown（`.md`）文件。三种用法：

- **图形界面**：双击打开窗口，拖入文件或文件夹，逐个文件显示进度，可选输出位置
- **拖到图标上 / 访达「分享」菜单**：不用先打开窗口，文件会自动加入并开始转换
- **旧版拖放小应用**（AppleScript droplet）：不需要 Xcode，行为保持原样

基于微软开源的 [markitdown](https://github.com/microsoft/markitdown)，Swift（AppKit）界面 + Python 转换脚本，无需打开终端。

> ⚠️ **本应用不包含 Python 和 markitdown。** 它会调用你 Mac 上已安装 markitdown 的 Python 3.10+。最简单的安装方式：`pipx install "markitdown[pdf,docx,pptx,xlsx]"`。如果找不到，应用会在启动时和「设置」里提示。详见 [markitdown / Python 环境](#markitdown--python-环境)。

> **状态**：Swift 图形界面已在 macOS 26 / Apple 芯片（系统语言 繁體中文）上手动测试通过：构建、拖到图标、中文与带空格文件名、文件数上限、重新加入、退出确认、设置面板、Python 环境自动检测、本地化。另已验证：访达「分享」菜单实机效果（需先在系统设置里启用一次）、`./build.sh --release` 打包、自定义 Python 位置和英文界面。**尚未检查**：简体中文界面与「关于」面板的外观。设计与测试清单见 [docs/PLAN-SWIFT-UI.md](docs/PLAN-SWIFT-UI.md)。

## 功能

- 支持 PDF / DOCX / PPTX / XLSX / XLS / HTML / CSV / TXT / EPUB
- 转换结果与源文件同名（`.md`），默认保存在原文件旁，也可以选择统一的输出文件夹
- 同名文件自动加 `_1`、`_2` 后缀，**不会覆盖已有文件**；写入过程中被中止也不会留下写了一半的文件
- 一次可处理多个文件或整个文件夹（递归），每个文件单独显示 等待中 / 转换中 / ✓ / ✗
- 「设置」里可限制一次最多处理的文件数（默认 10），超出时有橙色警告
- 访达「分享」菜单、拖到图标、「打开方式」都能直接发送文件
- 转换时状态栏实时显示已用时间，完成后汇总行显示总用时（例如 `完成：成功 3 个，失败 0 个；用时：8.9 s`）
- 界面语言跟随系统：简体中文 / 繁體中文 / English
- 通用二进制（Apple 芯片 + Intel）

## 效果

![主窗口界面](docs/screenshot.png)

## 环境要求

- macOS 12+
- **Python 3.10+，并已安装 markitdown。这两者需要自行安装，并未随应用一起提供**（见下）
- 构建 Swift 图形界面版需要 Xcode Command Line Tools：`xcode-select --install`
  （没有的话可以用 `./build.sh --droplet-only` 只构建旧的拖放小应用）

## 🚀 一键安装

**打开「终端」（按 `Command + 空格` 输入"终端"），把下面整段复制粘贴进去，回车即可自动完成安装：**

```bash
git clone https://github.com/im4saken/markdown-converter-macos.git && cd markdown-converter-macos && ./build.sh && cp -R "dist/Markdown 转换器.app" /Applications/
```

安装完成后：

1. 打开「应用程序」（`Command + Shift + A`），找到 **Markdown 转换器**
2. 双击打开窗口，或者把要转的 PDF / Word / PPT / Excel 文件**直接拖到图标上**松手
3. 转换好的同名 `.md` 文件自动出现在原文件旁边（或你选的输出文件夹）

> 构建时如果本机 Python 还没有 `markitdown`，`build.sh` 会自动安装（含 PDF / Word / PPT / Excel 支持），需要 1-3 分钟，请耐心等待。
> 如果自动安装失败（Homebrew / 系统 Python 通常禁止 `pip --user`），Swift 版仍会继续构建：应用运行时会自己查找 pipx / venv 里的 markitdown。推荐先 `pipx install "markitdown[pdf,docx,pptx,xlsx]"`；也可以 `PYTHON=<已装好 markitdown 的 python> ./build.sh` 指定。旧版 `--droplet-only` 需要路径写死，所以安装失败会直接报错。
> 构建 Swift 版本需要 Xcode Command Line Tools；没有的话见下面的 `--droplet-only`。

## 构建说明（分步）

上面的一行命令等价于：

```bash
git clone https://github.com/im4saken/markdown-converter-macos.git
cd markdown-converter-macos
./build.sh
cp -R "dist/Markdown 转换器.app" /Applications/
```

`build.sh` 的用法：

| 命令 | 结果 |
|---|---|
| `./build.sh` | 构建 Swift 图形界面版（本地构建：检查/安装 markitdown，并把当前 Python 路径写入 `config.json`） |
| `./build.sh --release` | 同上，但不写 `config.json`（可在别的电脑上用），并打包 `dist/Markdown-Converter-macOS-universal.zip` |
| `./build.sh --droplet-only` | 只构建旧的 AppleScript 拖放小应用，不需要 Xcode |

Swift 版本的构建步骤：分别编译 arm64 与 x86_64 并用 `lipo` 合并 → 编译分享扩展 → 组装 `.app`（脚本、图标、各语言文字）→ 生成 `Info.plist` → 临时（ad-hoc）签名。产物在 `dist/Markdown 转换器.app`。

## 旧版拖放小应用的手动构建（可选）

```bash
# 1. 安装依赖
python3 -m pip install --user "markitdown[pdf,docx,pptx,xlsx]"

# 2. 编译应用（把 __PYTHON_PATH__ 换成你的 python 路径）
sed "s|__PYTHON_PATH__|$(which python3)|" main.applescript > /tmp/main.applescript
osacompile -o /tmp/MarkdownConverter.app /tmp/main.applescript

# 3. 组装
cp convert.py /tmp/MarkdownConverter.app/Contents/Resources/
cp icon/icon.icns /tmp/MarkdownConverter.app/Contents/Resources/
```

## 图形界面用法

界面语言跟随系统设置（简体中文 / 繁體中文 / English）；文字在 `swift/Strings.swift` 和 `swift/Resources/*.lproj/` 中，新增语言只需再加一个 `.lproj` 并在 `build.sh` 的 `CFBundleLocalizations` 里登记。

1. 双击 **Markdown 转换器** 打开窗口（右上角的齿轮 ⚙︎ 是「设置」入口，快捷键 `⌘,`）
2. 把文件或文件夹拖进虚线框，或点「添加文件…」（文件夹会递归收集支持的文件）
3. 需要的话，在底部选择输出位置（默认保存在原文件旁边；自定义文件夹时所有结果放在同一个文件夹，重名自动加 `_1`、`_2`）
4. 点「开始转换」，每个文件会显示 等待中 → 转换中 → ✓ / ✗；双击已转换的行可在 Finder 中显示结果。已转换或失败的文件再次拖入会重新排队（例如 `.md` 被删了），正在等待的重复文件会被忽略
5. 直接把文件拖到应用图标上（或「打开方式」）也可以：文件会加入列表并**自动开始转换**

### 分享菜单（Share Sheet）

不用先打开应用：在访达里选中文件 →「分享」(或右键 → 分享) → **Markdown Converter**，文件会交给应用并自动开始转换。

- 把应用放到 `/Applications` 并打开一次，系统才会发现这个分享扩展
- 第一次需要手动启用：**系统设置 → 隐私与安全性 → 扩展 → 分享**（macOS 13+ 在 **登录项与扩展** 里），勾选 Markdown Converter
- 没出现在菜单里？终端执行：
  ```bash
  pluginkit -a "/Applications/Markdown 转换器.app/Contents/PlugIns/MarkdownConverterShare.appex"
  pluginkit -e use -i com.local.markdown-converter.share
  ```
- 分享时提示「无法打开指定的文件或 URL」？通常是直接覆盖安装的 App 之后，系统里的登记信息过期了。重新登记即可：
  ```bash
  /System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Support/lsregister -f "/Applications/Markdown 转换器.app"
  ```
  （想看转交失败的原因：`log show --last 5m --predicate 'subsystem == "com.local.markdown-converter.share"'`）
- 扩展只负责转交文件，转换仍由主应用完成；不支持的格式（例如图片、`.md`）会由扩展先过滤：分享面板会短暂显示“已跳过 N 个文件：不支持的格式”，只把支持的文件送进 App（系统不允许沙盒扩展把 App 未声明的类型转交给它）

### 一次最多处理的文件数

菜单「设置…」（`⌘,`）里可以设置「一次最多处理的文件数」（默认 10，范围 1–1000）：

- 窗口里「添加文件」按钮旁显示 `待转换：已有 / 上限`，达到上限变橙色
- 超出上限的文件**不会加入列表**，底部状态栏用橙色提示“有 N 个文件未加入…”（这条提示会保留到本轮转换的汇总行里，例如 `完成：成功 10 个，失败 0 个；有 2 个文件未加入…`），已转换完成的文件不占名额，可以分几轮处理
- 设置值超过 500 时，设置面板会提示“批量太大可能很慢，并占用较多内存”

### markitdown / Python 环境

应用本身**不包含** markitdown，它会调用一个已经装好 markitdown 的 Python（3.10+）。推荐用 pipx 安装：

```bash
pipx install "markitdown[pdf,docx,pptx,xlsx]"
```

- **启动检查**：窗口顶部一行显示当前环境，例如 `✓ markitdown 0.1.x · Python 3.12.x · /路径/python`。检查在后台进行，不会拖慢启动；**只有第一次（或上次检查失败、改了设置、该 Python 被删）才会真的启动 Python 去检查**，通过后会记住结果，以后启动不再检查。
- **没找到 / 不能用**：顶部提示变橙色并出现「去设置…」按钮；此时仍可添加文件，「开始转换」暂时不可用，拖到图标上的文件会排队，**环境修好后自动开始**。回到应用窗口时会自动重新检查（比如刚在终端里装完）。
- **自动模式**按顺序查找：构建时写入的 `config.json`（仅本地构建）→ `~/.venvs/markitdown` → pipx / uv 的 markitdown 环境 → `/opt/homebrew/bin/python3` → `/usr/local/bin/python3`。
- **自定义位置**：菜单「设置…」（`⌘,`）里选「自定义位置」→「选择…」。可以选三种东西，应用会自己找出对应的 Python：
  1. python 可执行文件
  2. 虚拟环境文件夹（如 `~/.venvs/markitdown`、pipx 的 `venvs/markitdown`）
  3. `markitdown` 命令本身（如 `~/.local/bin/markitdown`，会读取它的 `#!` 行）

  选择后会立刻检查（能运行、版本 ≥ 3.10、能 `import markitdown`），不通过不会保存，并说明原因。自定义位置失效时**不会悄悄回退**到自动模式，而是提示并让你切换。
- 设置面板里还有「重新检查」和「复制安装命令」；应用菜单里也有「选择 Python…」「重新检查 Python」。

### 首次打开下载的版本

发布版使用临时（ad-hoc）签名，未经过 Apple 公证，首次打开会被 Gatekeeper 拦截：

- 打开「系统设置 → 隐私与安全性」，在底部点「仍要打开」；或者
- 终端执行：`xattr -dr com.apple.quarantine "/Applications/Markdown 转换器.app"`

## 拖放小应用（旧版）用法

1. 双击图标会显示使用说明
2. 把一个或多个文件拖到图标上松手
3. 等待转换完成，点「好」关闭结果框
4. 在源文件旁边找到同名 `.md` 文件

## 工作原理

| 层 | 技术 |
|---|---|
| 图形界面 | Swift + AppKit（`swift/`，无第三方依赖），负责窗口、拖放、设置、本地化 |
| 分享菜单 | 沙盒分享扩展（`share-extension/`），只把文件转交给主应用 |
| 转换脚本 | `convert.py`：重名保护、原子写入、`--stream` 逐文件输出协议、`--outdir` |
| 界面 ↔ 脚本 | 界面启动 `convert.py --stream`，按行读取 `start / ok / fail`（以序号对应文件） |
| 转换引擎 | [microsoft/markitdown](https://github.com/microsoft/markitdown)（文件类型识别用其内置的 magika） |
| 旧版入口 | AppleScript droplet（`main.applescript`，`--droplet-only`） |

## 项目结构

```
.
├── convert.py          # 核心转换脚本（--stream / --outdir）
├── swift/              # Swift 图形界面（AppKit，无第三方依赖）
│   ├── main.swift, AppDelegate.swift, MainWindowController.swift
│   ├── DropZoneView.swift, FileItem.swift, Converter.swift
│   ├── Environment.swift  # Python / markitdown 检测、自定义位置
│   ├── Settings.swift  # 设置（一次最多处理的文件数、Python）与设置窗口
│   ├── Strings.swift   # 所有界面文字（NSLocalizedString）
│   └── Resources/      # en / zh-Hans / zh-Hant 的 .lproj
├── share-extension/    # 分享菜单扩展（.appex）及其本地化、沙盒 entitlements
├── main.applescript    # 旧版拖放应用源码（AppleScript，--droplet-only）
├── docs/PLAN-SWIFT-UI.md  # 设计方案、实现状态与测试清单
├── build.sh            # 构建脚本（--release / --droplet-only）
├── icon/
│   ├── icon_1024.png   # 图标源文件（1024px）
│   └── icon.icns       # 编译后的 macOS 图标
├── LICENSE
├── README.md           # English
├── README.zh-Hant.md   # 繁體中文
└── README.zh-Hans.md   # 简体中文
```

## 致谢

- 基于 [unim1012-netizen/markdown-converter-macos](https://github.com/unim1012-netizen/markdown-converter-macos)（MIT）。转换引擎：[microsoft/markitdown](https://github.com/microsoft/markitdown)（MIT）。
- App 图标：原始图像由 Google Gemini 生成（2026）；使用 Pillow 套用图标形状并封装。

## License

[MIT](LICENSE)
