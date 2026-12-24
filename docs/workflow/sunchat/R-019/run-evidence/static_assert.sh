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

# ---- SA-3 viewport meta + safe-area 补边 + 横屏(变更清单 #1/#2/#8)----
# SA-3a: meta 第 6 行含 viewport-fit=cover;canary 8–67 仍完整(git diff 行数=1 另行核对)
if sed -n '6p' "$IDX" | grep -q 'viewport-fit=cover' \
   && sed -n '8p' "$IDX" | grep -q 'R-016' \
   && sed -n '8,67p' "$IDX" | grep -q "send('page.canary', 'inline-boot')" \
   && sed -n '67p' "$IDX" | grep -qx '    </script>'; then
  pass "SA-3a meta:6 viewport-fit=cover + canary 8–67 不触"
else
  fail "SA-3a meta:6 viewport-fit=cover + canary 8–67 不触"
fi
# SA-3b: .mv-bar 含 safe-area-inset-top
grep '^\.mv-bar {' "$MV" | grep -q 'safe-area-inset-top' \
  && pass "SA-3b .mv-bar inset-top" || fail "SA-3b .mv-bar inset-top"
# SA-3c: .mv-in 含 safe-area-inset-left+right
grep '^\.mv-in {' "$MV" | grep -q 'safe-area-inset-left' && grep '^\.mv-in {' "$MV" | grep -q 'safe-area-inset-right' \
  && pass "SA-3c .mv-in inset-left+right" || fail "SA-3c .mv-in inset-left+right"
# SA-3d: @media (orientation: landscape) 在位且含横向 safe-area
if grep -q '@media (orientation: landscape)' "$MV" \
   && sed -n '/@media (orientation: landscape)/,/^}/p' "$MV" | grep -q 'safe-area-inset-left' \
   && sed -n '/@media (orientation: landscape)/,/^}/p' "$MV" | grep -q 'safe-area-inset-right'; then
  pass "SA-3d 横屏媒体查询+横向 safe-area"
else
  fail "SA-3d 横屏媒体查询+横向 safe-area"
fi

# ---- SA-4 输入区图标化 + 点击目标 + 气泡媒体(变更清单 #3/#4/#5)----
# SA-4a: .mv-btn 44×44
grep '^\.mv-btn {' "$MV" | grep -q 'min-width: 44px' && grep '^\.mv-btn {' "$MV" | grep -q 'min-height: 44px' \
  && pass "SA-4a .mv-btn 44×44" || fail "SA-4a .mv-btn 44×44"
# SA-4b: textarea flex:1 + min-width:0
grep '^\.mv-in textarea {' "$MV" | grep -q 'flex: 1' && grep '^\.mv-in textarea {' "$MV" | grep -q 'min-width: 0' \
  && pass "SA-4b textarea flex:1+min-width:0" || fail "SA-4b textarea flex:1+min-width:0"
# SA-4c: .mv-send/.mv-sel min-height:40px(+发送 flex:none)
grep '^\.mv-send {' "$MV" | grep -q 'min-height: 40px' && grep '^\.mv-send {' "$MV" | grep -q 'flex: none' \
  && grep '^\.mv-sel {' "$MV" | grep -q 'min-height: 40px' \
  && pass "SA-4c .mv-send/.mv-sel ≥40px" || fail "SA-4c .mv-send/.mv-sel ≥40px"
# SA-4d: .mv-imgs img 45% 且无 140px(宽)
grep '^\.mv-imgs img {' "$MV" | grep -q 'max-width: 45%' && ! grep '^\.mv-imgs img {' "$MV" | grep -q 'max-width: 140px' \
  && pass "SA-4d .mv-imgs img 45%" || fail "SA-4d .mv-imgs img 45%"
# SA-4e: .mv-bub overflow-wrap:anywhere
grep '^\.mv-bub {' "$MV" | grep -q 'overflow-wrap: anywhere' \
  && pass "SA-4e .mv-bub overflow-wrap" || fail "SA-4e .mv-bub overflow-wrap"
# SA-4f: 身份保留(夹具③——基线与改造后均须绿)
TPL=$(sed -n '/<template>/,/<\/template>/p' "$MV")
b4f=1
for t in 'ref="imgInput"' 'ref="videoInput"' 'ref="poseInput"' 'ref="audioInput"'; do
  printf '%s\n' "$TPL" | grep -q "$t" || b4f=0
done
for h in 'onPickImages' 'onPickVideo' 'maybePoseGuideThenPick' 'toggleMic' 'onPickAudio' '@click="send"'; do
  printf '%s\n' "$TPL" | grep -q "$h" || b4f=0
done
[ "$b4f" = 1 ] && pass "SA-4f 身份保留(4 input+6 handler 引用)" || fail "SA-4f 身份保留(4 input+6 handler 引用)"

# ---- SA-5 键盘跟随 + ui.kb evt(变更清单 #7)----
# SA-5a: visualViewport feature-detect + resize passive 监听
grep -q 'window.visualViewport' "$MV" \
  && grep -q "addEventListener('resize', onKbResize, { passive: true })" "$MV" \
  && pass "SA-5a visualViewport+resize passive" || fail "SA-5a visualViewport+resize passive"
# SA-5b: 底部守卫 80px 内 scrollTop 跟随
grep -q 'scrollHeight - el.scrollTop - el.clientHeight < 80' "$MV" && grep -q 'el.scrollTop = el.scrollHeight' "$MV" \
  && pass "SA-5b 底部守卫 80+scrollTop 跟随" || fail "SA-5b 底部守卫 80+scrollTop 跟随"
# SA-5c: ui.kb 字面量 + 150px 阈值去重
grep -q "ui.kb" "$MV" && grep -q 'Math.abs(vv.height - kbH) >= 150' "$MV" \
  && pass "SA-5c ui.kb+150 去重" || fail "SA-5c ui.kb+150 去重"
# SA-5d: onUnmounted removeEventListener
grep -q 'onUnmounted' "$MV" && grep -q "removeEventListener('resize', onKbResize)" "$MV" \
  && pass "SA-5d onUnmounted 移除" || fail "SA-5d onUnmounted 移除"
# SA-5e: 逻辑行数 ≤15(键盘跟随块至 passive 监听行,不含空行/注释,wc 复核)
SA5E=$(sed -n '/R-019: 键盘跟随/,/passive: true/p' "$MV" | grep -vE '^[[:space:]]*(//|$)' | wc -l)
[ "$SA5E" -le 15 ] && pass "SA-5e 逻辑行数 $SA5E ≤15" || fail "SA-5e 逻辑行数 $SA5E >15"

echo "— static_assert[$LABEL] @ sunchat/R-019: FAIL=$FAIL"
[ "$FAIL" = 0 ]