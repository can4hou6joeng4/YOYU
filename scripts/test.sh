#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if ! command -v xcodegen >/dev/null; then
    printf '%s\n' '未找到 XcodeGen，请先安装 2.46.0。' >&2
    exit 1
fi
VERSION="$(xcodegen --version)"
if [[ "$VERSION" != "Version: 2.46.0" ]]; then
    printf '请使用 XcodeGen 2.46.0；当前为 %s\n' "$VERSION" >&2
    exit 1
fi
python3 -I scripts/test-tooling.py
xcodebuild -version
xcodegen generate
if [[ -n "${YOYU_DESTINATION:-}" ]]; then
    DESTINATION="$YOYU_DESTINATION"
else
    DEVICE="$(python3 -I scripts/select-simulator.py)"
    DESTINATION="platform=iOS Simulator,id=$DEVICE"
fi
printf '测试目标：%s\n' "$DESTINATION"

# 只清理本脚本创建、带标记的结果目录，不清理其他报告或已有 Archive。
REPORTS="$ROOT/artifacts/reports/verification"
for PARENT in "$ROOT/artifacts" "$ROOT/artifacts/reports"; do
    if [[ -L "$PARENT" ]]; then
        printf '%s\n' '拒绝向符号链接的产物目录写入或清理。' >&2
        exit 1
    fi
done
if [[ -e "$REPORTS" || -L "$REPORTS" ]]; then
    if [[ -L "$REPORTS" || ! -f "$REPORTS/.yoyu-managed" ]]; then
        printf '%s\n' '拒绝清理没有管理标记或指向其他位置的报告目录。' >&2
        exit 1
    fi
    rm -rf "$REPORTS"
fi
mkdir -p "$REPORTS"
touch "$REPORTS/.yoyu-managed"
xcodebuild -project YOYU.xcodeproj -scheme Yoyu \
    -destination "$DESTINATION" -configuration Debug \
    -parallel-testing-enabled NO -retry-tests-on-failure -test-iterations 2 \
    -derivedDataPath "$ROOT/artifacts/debug/DerivedData" \
    -resultBundlePath "$REPORTS/Tests.xcresult" \
    build test "$@" 2>&1 | tee "$REPORTS/test.log"
