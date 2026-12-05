#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""检查新构建的 App，不读取配置内容。用法：python3 -I scripts/check-public-bundle.py <Yoyu.app>"""
from pathlib import Path
import sys


def main():
    if len(sys.argv) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    bundle = Path(sys.argv[1])
    if not bundle.is_dir() or bundle.suffix != ".app":
        print("请输入存在的 .app 目录", file=sys.stderr)
        return 2
    prohibited = {"localaiconfig.plist", "racket.jpg", ".env"}
    found = [str(path.relative_to(bundle)) for path in bundle.rglob("*")
             if path.name.lower() in prohibited or path.name.lower().startswith(".env.")]
    if found:
        print("公开产物检查失败，包含禁止打包的文件：", file=sys.stderr)
        print("\n".join(found), file=sys.stderr)
        return 1
    print("公开产物检查通过：未包含本地 AI 配置、内置私人球拍照片或 .env 文件。")
    print("此检查仅覆盖已知禁止文件，不替代历史审查、密钥扫描或素材权利核实。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
