#!/usr/bin/env bash
# R-019 static_assert.sh — 实现步骤静态断言(SA-2 起,按步骤追加)
# 用法:
#   bash docs/workflow/sunchat/R-019/run-evidence/static_assert.sh          # 对工作区
#   bash docs/workflow/sunchat/R-019/run-evidence/static_assert.sh <ref>    # 对 git 快照(负对照)
# 扫描面=可执行体(5 边界源文件 + dist),朴素 includes/grep(OPT-029/OPT-012)
set -u
cd "$(git rev-parse --show-toplevel)"

REF="${1:-}"
TMP=""
if [ -n "$REF" ]; then
  TMP=$(mktemp -d)
  for f in frontend/index.html frontend/src/pages/MobileView.vue frontend/src/pages/ChatView.vue frontend/src/App.vue frontend/src/assets/main.css; do
    mkdir -p "$TMP/$(dirname "$f")"
    git show "$REF:$f" > "$TMP/$f"
  done
  ROOT="$TMP"
  LABEL="ref=$REF(负对照)"
else
  ROOT="."
  LABEL="worktree"
fi
trap '[ -n "$TMP" ] && rm -rf "$TMP"' EXIT

IDX="$ROOT/frontend/index.html"
MV="$ROOT/frontend/src/pages/MobileView.vue"
CV="$ROOT/frontend/src/pages/ChatView.vue"
APP="$ROOT/frontend/src/App.vue"
CSS="$ROOT/frontend/src/assets/main.css"

FAIL=0
pass() { echo "[PASS] $1"; }
fail() { echo "[FAIL] $1"; FAIL=$((FAIL+1)); }

# 计数:vh 行后紧跟 dvh 行的"紧邻对"数
pairs() { # $1=file
  awk '/height: 100vh;/{v=NR;next} /height: 100dvh;/{if(v==NR-1)p++} END{print p+0}' "$1"
}
# 选择器块内是否含 dvh(块=selector { … })
block_has() { # $1=file $2=selector
  awk -v sel="$2" '$0 ~ sel" \\{?"{inb=1} inb && /height: 100dvh;/{f=1} inb && /^\}/{inb=0} END{exit !f}' "$1"
}

# ---- SA-2 壳高度双声明(变更清单 #6)----
[ "$(pairs "$CV")" = 1 ] && block_has "$CV" '\.chat-view' \
  && pass "SA-2a ChatView .chat-view 双声明" || fail "SA-2a ChatView .chat-view 双声明"
[ "$(pairs "$APP")" = 2 ] && block_has "$APP" '#app' && block_has "$APP" '\.app-layout' \
  && pass "SA-2b App #app+.app-layout 双声明" || fail "SA-2b App #app+.app-layout 双声明"
[ "$(pairs "$CSS")" = 1 ] && block_has "$CSS" '#app' \
  && pass "SA-2c main.css #app 双声明" || fail "SA-2c main.css #app 双声明"
grep '^\.mv {' "$MV" | grep -q 'height: 100vh;' && grep '^\.mv {' "$MV" | grep -q 'height: 100dvh;' \
  && pass "SA-2d .mv 双声明(vh 回退+dvh)" || fail "SA-2d .mv 双声明(vh 回退+dvh)"

echo "— static_assert[$LABEL] @ sunchat/R-019: FAIL=$FAIL"
[ "$FAIL" = 0 ]