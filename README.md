# Markdown 转换器 · macOS 拖放式文档转换小工具

把 PDF、Word、PPT、Excel、HTML 等文件**直接拖到图标上**，自动转换成同名的 Markdown（`.md`）文件，保存在原文件旁边。

基于微软开源的 [markitdown](https://github.com/microsoft/markitdown)，用 AppleScript 拖放应用（droplet）+ Python 实现，无需打开终端。

## 功能

- 一键拖放转换：PDF / DOCX / PPTX / XLSX / XLS / HTML / CSV / 纯文本
- 转换结果与源文件同名（`.md`），保存在原文件旁
- 同名文件自动加 `_1`、`_2` 后缀，**不会覆盖已有文件**
- 支持一次拖入多个文件，逐个转换
- 转换完成后弹窗汇报成功 / 失败数量
- **图形界面（Swift）**：双击打开窗口，拖入文件 / 文件夹，逐文件显示状态，可选择输出文件夹

## 效果

![icon](icon/icon_1024.png)

## 环境要求

- macOS 12+
- Python 3.10+，并已安装 markitdown（见下）
- 构建 Swift 图形界面版需要 Xcode Command Line Tools：`xcode-select --install`
  （没有的话可以用 `./build.sh --droplet-only` 只构建旧的拖放小应用）

## 🚀 一键安装

**打开「终端」（按 `Command + 空格` 输入"终端"），把下面整段复制粘贴进去，回车即可自动完成安装：**

```bash
git clone https://github.com/im4saken/markdown-converter-macos.git && cd markdown-converter-macos && ./build.sh && cp -R "dist/Markdown 转换器.app" /Applications/
```

安装完成后：

1. 打开「应用程序」（`Command + Shift + A`），找到 **Markdown 转换器**
2. 把要转的 PDF / Word / PPT / Excel 文件**直接拖到图标上**松手
3. 转换好的同名 `.md` 文件自动出现在原文件旁边

> 第一次运行会自动安装 `markitdown` 依赖（含 PDF / Word / PPT / Excel 支持），需要 1-3 分钟，请耐心等待。

## 构建说明（分步）

上面的一行命令等价于：

```bash
git clone https://github.com/im4saken/markdown-converter-macos.git
cd markdown-converter-macos
./build.sh
cp -R "dist/Markdown 转换器.app" /Applications/
```

`build.sh` 会自动完成：

1. 检查 / 安装 `markitdown[pdf,docx,pptx,xlsx]`
2. 编译 AppleScript 拖放应用
3. 组装转换脚本与图标

## 手动构建（可选）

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

1. 双击 **Markdown 转换器** 打开窗口
2. 把文件或文件夹拖进虚线框，或点「添加文件…」（文件夹会递归收集支持的文件）
3. 需要的话，在底部选择输出位置（默认保存在原文件旁边；自定义文件夹时所有结果放在同一个文件夹，重名自动加 `_1`、`_2`）
4. 点「开始转换」，每个文件会显示 等待中 → 转换中 → ✓ / ✗；双击已转换的行可在 Finder 中显示结果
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
- 扩展只负责转交文件，转换仍由主应用完成；不支持的格式会在主窗口提示“已忽略”

### 一次最多处理的文件数

菜单「设置…」（`⌘,`）里可以设置「一次最多处理的文件数」（默认 100，范围 1–1000）：

- 窗口里「添加文件」按钮旁显示 `待转换：已有 / 上限`，达到上限变橙色
- 超出上限的文件**不会加入列表**，底部状态栏用橙色提示“有 N 个文件未加入…”，已转换完成的文件不占名额，可以分几轮处理
- 设置值超过 500 时，设置面板会提示“批量太大可能很慢，并占用较多内存”

**Python 查找顺序**（找到第一个能 `import markitdown` 的）：菜单里「选择 Python…」设置的路径 → 构建时写入的 `config.json`（仅本地构建）→ `~/.venvs/markitdown` → pipx / uv 的 markitdown 环境 → `/opt/homebrew/bin/python3` → `/usr/local/bin/python3`。
都找不到时会弹窗提示，可以手动选择。推荐用 pipx 安装：

```bash
pipx install "markitdown[pdf,docx,pptx,xlsx]"
```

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
| 拖放入口 | AppleScript droplet（`main.applescript`） |
| 转换引擎 | [microsoft/markitdown](https://github.com/microsoft/markitdown) |
| 文件类型识别 | magika（markitdown 内置） |
| 转换脚本 | `convert.py`（含重名保护、批量处理） |

## 项目结构

```
.
├── convert.py          # 核心转换脚本（--stream / --outdir）
├── swift/              # Swift 图形界面（AppKit，无第三方依赖）
├── share-extension/    # 分享菜单扩展（.appex）
├── main.applescript    # 旧版拖放应用源码（AppleScript，--droplet-only）
├── docs/PLAN-SWIFT-UI.md  # 设计方案
├── build.sh            # 构建脚本（--release / --droplet-only）
├── icon/
│   ├── icon_1024.png   # 图标源文件（1024px）
│   └── icon.icns       # 编译后的 macOS 图标
├── LICENSE
└── README.md
```

## License

[MIT](LICENSE)
