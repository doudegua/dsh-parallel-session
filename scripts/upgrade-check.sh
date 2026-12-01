#!/bin/bash
# DSH 升级后的兼容性检查清单（只读 + 本地构建自检，不改 profile / 不重启应用）。
#
#   bash scripts/upgrade-check.sh
#
# 1) 当前 DSH / Node 版本与插件声明的 engines 是否匹配
# 2) host / client 自检是否仍然全绿（校验插件自己的契约）
# 3) profile 里有没有兼容性豁免记录（compatibility.json）
# 4) 提示下一步真机冒烟
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

DSH_BIN="${DSH_BIN:-/Applications/DeepSeek Harness.app/Contents/Resources/runtime/cli/bin/dsh}"
DSH_HOME_DIR="${DSH_HOME:-$HOME/.dsh}"

echo "== 1. 版本 =="
if [ -x "$DSH_BIN" ]; then
  printf '  dsh CLI      : %s\n' "$("$DSH_BIN" --version 2>/dev/null || echo '?')"
else
  printf '  dsh CLI      : (未找到: %s)\n' "$DSH_BIN"
fi
printf '  node (shell) : %s\n' "$(node -v 2>/dev/null || echo '?')"
node --input-type=module -e '
import { readFileSync } from "node:fs"
const pkg = JSON.parse(readFileSync(process.argv[1], "utf8"))
console.log("  plugin       : " + pkg.name + "@" + pkg.version)
console.log("  engines.dsh  : " + (pkg.engines?.dsh ?? "(未声明)"))
console.log("  engines.node : " + (pkg.engines?.node ?? "(未声明)"))
' "$ROOT/package.json"

echo
echo "== 2. 构建与自检 =="
if bash "$ROOT/scripts/build.sh"; then
  echo "  build/self-check: OK"
else
  echo "  build/self-check: FAIL —— 先修这里，再谈真机" >&2
  exit 1
fi

echo
echo "== 3. profile 兼容性豁免 =="
compat="$DSH_HOME_DIR/profiles/desktop/compatibility.json"
if [ -f "$compat" ]; then
  cat "$compat"
else
  echo "  (无 compatibility.json：没有任何版本豁免，按引擎声明严格判断)"
fi

echo
echo "== 4. 下一步 =="
echo "  1) 重启 DSH 或在插件页把 dsh-parallel-session 关掉再打开（热加载）"
echo "  2) 新开一个会话，调用 spawn_parallel_session(start=false) 冒烟一次"
echo "  3) 若启动日志出现 \"disabling profile plugin ... incompatible with dsh ...\"："
echo "     - 先升级插件自身；实在需要临时放行才用（注意风险提示）："
echo "       dsh plugin --profile desktop allow-version <pkg>@<ver> --dsh-version <exact> --accept-risk"
echo "     - 查看现有豁免：dsh plugin --profile desktop version-exemptions"
