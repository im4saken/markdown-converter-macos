#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""MarkItDown 转换器核心逻辑：把拖入的文件转成同名 .md

用法:
    convert.py [--stream] [--outdir DIR] [--] FILE...

--stream   实时输出按文件的协议行（制表符分隔，见 docs/PLAN-SWIFT-UI.md §4.3）：
               start<TAB>index
               ok<TAB>index<TAB>输出文件绝对路径
               fail<TAB>index<TAB>错误信息
           最后一行仍是原来的汇总行。不加 --stream 时输出与旧版完全一致。
--outdir   把 .md 写到指定目录（默认写在源文件旁边）；目录内同样防重名。
"""
import os
import sys


def _free_output_path(directory, stem):
    """返回 directory 下第一个不存在的 stem.md / stem_1.md / ..."""
    out = os.path.join(directory, stem + ".md")
    n = 1
    while os.path.exists(out):
        out = os.path.join(directory, f"{stem}_{n}.md")
        n += 1
    return out


def _write_atomic_no_overwrite(directory, stem, text):
    """先写临时文件，再以“不覆盖”的方式落到最终名字，返回最终路径。

    被中途终止时不会留下写了一半的 .md。
    """
    tmp = os.path.join(directory, f".{stem}.md.tmp-{os.getpid()}")
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(text)
    try:
        while True:
            out = _free_output_path(directory, stem)
            try:
                os.link(tmp, out)  # 目标已存在则抛 FileExistsError，不会覆盖
                return out
            except FileExistsError:
                continue  # 刚好被别人占用了，换下一个名字
            except OSError:
                # 文件系统不支持硬链接：退回到 rename（极小的竞争窗口）
                out = _free_output_path(directory, stem)
                os.rename(tmp, out)
                tmp = None
                return out
    finally:
        if tmp is not None and os.path.exists(tmp):
            os.unlink(tmp)


def convert_one(md, path, outdir=None):
    """转换单个文件，返回 (状态, 消息, 输出路径或错误信息)。"""
    if not os.path.isfile(path):
        return "跳过", "不是文件", "不是文件"
    try:
        result = md.convert(path)
        text = result.text_content or ""
        stem = os.path.splitext(os.path.basename(path))[0]
        directory = outdir if outdir else (os.path.dirname(path) or ".")
        out = _write_atomic_no_overwrite(directory, stem, text)
        return "成功", f"{os.path.basename(path)} → {os.path.basename(out)}", out
    except Exception as e:
        err = f"{e}"
        return "失败", f"{os.path.basename(path)}：{e}", err


def _clean(s):
    """协议行里的错误信息必须单行、无制表符。"""
    return " ".join(str(s).replace("\t", " ").replace("\r", " ").split("\n"))


def parse_args(argv):
    stream = False
    outdir = None
    paths = []
    i = 0
    while i < len(argv):
        a = argv[i]
        if a == "--":
            paths.extend(argv[i + 1:])
            break
        if a == "--stream":
            stream = True
        elif a == "--outdir":
            i += 1
            if i >= len(argv):
                print("--outdir 需要一个目录参数", file=sys.stderr)
                sys.exit(2)
            outdir = argv[i]
        elif a.startswith("--outdir="):
            outdir = a[len("--outdir="):]
        else:
            paths.append(a)
        i += 1
    return stream, outdir, paths


def main():
    stream, outdir, paths = parse_args(sys.argv[1:])
    if not paths:
        print("没有收到文件。请把文件拖到图标上。")
        return

    if outdir:
        os.makedirs(outdir, exist_ok=True)

    proto = None
    if stream:
        # 协议走真正的 stdout；markitdown/依赖库的杂项输出一律改到 stderr
        proto = sys.stdout
        sys.stdout = sys.stderr
        try:
            proto.reconfigure(encoding="utf-8")
        except Exception:
            pass

    def emit(line):
        if proto is not None:
            proto.write(line + "\n")
            proto.flush()

    from markitdown import MarkItDown  # 延迟导入，便于上面先配置好输出流

    md = MarkItDown()  # 整个批次只创建一次
    lines = []
    ok = fail = 0
    for idx, p in enumerate(paths):
        emit(f"start\t{idx}")
        status, msg, detail = convert_one(md, p, outdir)
        if status == "成功":
            ok += 1
            emit(f"ok\t{idx}\t{_clean(detail)}")
        else:
            fail += 1
            emit(f"fail\t{idx}\t{_clean(detail)}")
        lines.append(f"[{status}] {msg}")

    summary = [f"转换完成：成功 {ok} 个，失败 {fail} 个"] + lines
    out = proto if proto is not None else sys.stdout
    if stream:
        # 流模式只需要汇总行
        out.write(summary[0] + "\n")
        out.flush()
    else:
        for line in summary:
            print(line)


if __name__ == "__main__":
    main()
