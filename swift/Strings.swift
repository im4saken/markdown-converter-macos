import Foundation

/// 所有界面文字集中在这里，方便修改 / 以后做多语言。
enum S {
    static let appName = "Markdown 转换器"
    static let windowTitle = "Markdown 转换器"

    static let dropHint = "把 PDF / Word / PPT / Excel 等文件或文件夹拖到这里，\n或点击下方「添加文件…」"
    static let addFiles = "添加文件…"
    static let clearList = "清空列表"
    static let start = "开始转换"
    static let colFile = "文件"
    static let colStatus = "状态"

    static let outputNextToSource = "保存在原文件旁边（默认）"
    static let outputCustom = "自定义文件夹…"
    static let chooseEllipsis = "选择…"

    static let waiting = "等待中"
    static let converting = "转换中…"
    static let doneFormat = "✓ 已转换 → %@"
    static let failedFormat = "✗ 失败：%@"
    static let interrupted = "意外中断"

    static let statusIdle = "把文件拖进来，然后点「开始转换」"
    static let statusFindingPython = "正在查找 Python…"
    static let statusRunning = "正在转换…"
    static let summaryFormat = "完成：成功 %d 个，失败 %d 个"
    static let ignoredFormat = "已忽略 %d 个不支持的文件"
    static let alreadyListedFormat = "%d 个文件已在列表中"

    static let menuChoosePython = "选择 Python…"
    static let menuAbout = "关于 Markdown 转换器"
    static let menuQuit = "退出 Markdown 转换器"
    static let menuFile = "文件"
    static let menuWindow = "窗口"
    static let menuClose = "关闭窗口"
    static let menuMinimize = "最小化"

    static let pythonMissingTitle = "找不到装有 markitdown 的 Python"
    static let pythonMissingBody = "请先安装：\n\npipx install \"markitdown[pdf,docx,pptx,xlsx]\"\n\n或者手动选择一个已安装 markitdown 的 Python 解释器。"
    static let choosePythonButton = "选择 Python…"
    static let ok = "好"
    static let cancel = "取消"
    static let pythonSetTitle = "已设置 Python"
    static let pythonBadTitle = "这个 Python 不能 import markitdown"
    static let pythonBadBody = "请选择安装了 markitdown 的 Python（例如 pipx 或 venv 里的 bin/python）。"
    static let choosePythonPrompt = "选择装有 markitdown 的 python 可执行文件"
    static let scriptMissing = "应用包里缺少 convert.py，请重新构建。"
    static let launchFailedFormat = "无法启动转换进程：%@"
    static let quitWhileRunningTitle = "转换仍在进行"
    static let quitWhileRunningBody = "现在退出会中止转换（已完成的文件会保留）。"
    static let quit = "退出"
}
