#!/usr/bin/env bash
# R-019 step-1 基线核对 SA-B1~B8(改造前基线断言)
# 扫描面=可执行体:5 个边界源文件 + dist(OPT-012/OPT-029,不扫文档)
# 用法: bash docs/workflow/sunchat/R-019/run-evidence/baseline-check.sh
# 退出码: FAIL>0 → 1
set -u
cd "$(git rev-parse --show-toplevel)"

IDX=frontend/index.html
MV=frontend/src/pages/MobileView.vue
CV=frontend/src/pages/ChatView.vue
APP=frontend/src/App.vue
CSS=frontend/src/assets/main.css

FAIL=0
pass() { echo "[PASS] $1"; }
fail() { echo "[FAIL] $1"; FAIL=$((FAIL+1)); }

# SA-B1: meta 第 6 行无 viewport-fit(改造前)
if sed -n '6p' "$IDX" | grep -q 'name="viewport"' && ! sed -n '6p' "$IDX" | grep -q 'viewport-fit'; then
  pass "SA-B1 meta:6 无 viewport-fit"
else
  fail "SA-B1 meta:6 无 viewport-fit"
fi

# SA-B2: R-016 canary 第 8–67 行完整(注释首行+send('page.canary'+</script> 收尾)
CANARY=$(sed -n '8,67p' "$IDX")
if sed -n '8p' "$IDX" | grep -q 'R-016' \
   && printf '%s\n' "$CANARY" | grep -q "send('page.canary', 'inline-boot')" \
   && sed -n '67p' "$IDX" | grep -qx '    </script>'; then
  pass "SA-B2 canary 8–67 在位"
else
  fail "SA-B2 canary 8–67 在位"
fi

# SA-B3: .mv 仅 100dvh 单声明(MobileView 全文件无 100vh)
if grep -n '^\.mv {' "$MV" | grep -q 'height: 100dvh' && ! grep -q '100vh' "$MV"; then
  pass "SA-B3 .mv 100dvh 单声明"
else
  fail "SA-B3 .mv 100dvh 单声明"
fi

# SA-B4: 四处 100vh 定位(ChatView .chat-view / App #app / App .app-layout / main.css #app)
b4=1
[ "$(sed -n '767p' "$CV")" = "  height: 100vh;" ] && sed -n '766p' "$CV" | grep -q '^\.chat-view {' || b4=0
[ "$(sed -n '85p' "$APP")" = "  height: 100vh;" ] || b4=0
[ "$(sed -n '91p' "$APP")" = "  height: 100vh;" ] || b4=0
[ "$(sed -n '14p' "$CSS")" = "  height: 100vh;" ] && sed -n '13p' "$CSS" | grep -q '^#app {' || b4=0
if [ "$b4" = 1 ]; then pass "SA-B4 四处 100vh 定位"; else fail "SA-B4 四处 100vh 定位"; fi

# SA-B5: 四 hidden file input 在位(imgInput/videoInput/poseInput/audioInput)
b5=$(grep -cE 'ref="(imgInput|videoInput|poseInput|audioInput)" type="file"[^>]*hidden' "$MV")
if [ "$b5" = 4 ]; then pass "SA-B5 四 hidden input"; else fail "SA-B5 四 hidden input (count=$b5)"; fi

# SA-B6: .mv-btn padding 8px+13px 字号(≈33px 缺口现状)
if grep -n '^\.mv-btn {' "$MV" | grep -q 'padding: 8px 10px' && grep -n '^\.mv-btn {' "$MV" | grep -q 'font-size: 13px'; then
  pass "SA-B6 .mv-btn padding 8px+13px"
else
  fail "SA-B6 .mv-btn padding 8px+13px"
fi

# SA-B7: .mv-imgs img max-width:140px
if grep -n '^\.mv-imgs img {' "$MV" | grep -q 'max-width: 140px'; then
  pass "SA-B7 .mv-imgs img max-width:140px"
else
  fail "SA-B7 .mv-imgs img max-width:140px"
fi

# 排除项(夹具③):ChatView 既有 @media (max-width: 768px) 唯一且保留;MobileView 零 @media
if grep -q '@media (max-width: 768px)' "$CV" && ! grep -q '@media' "$MV"; then
  pass "SA-Bx 排除项:ChatView 768 唯一/MobileView 零 @media"
else
  fail "SA-Bx 排除项:ChatView 768 唯一/MobileView 零 @media"
fi

# SA-B8: 负对照——dist 双 absent(dist/index.html 无 viewport-fit;dist JS 无 ui.kb)
if [ -d frontend/dist ]; then
  if grep -q 'viewport-fit' frontend/dist/index.html; then
    fail "SA-B8 dist/index.html 无 viewport-fit"
  else
    pass "SA-B8 dist/index.html 无 viewport-fit"
  fi
  if grep -rq 'ui\.kb' frontend/dist/assets/ 2>/dev/null; then
    fail "SA-B8 dist JS 无 ui.kb"
  else
    pass "SA-B8 dist JS 无 ui.kb"
  fi
else
  echo "[SKIP] SA-B8 dist 不存在——先 npm run build 再复跑"
fi

echo "— baseline-check @ sunchat/R-019 step-1: FAIL=$FAIL"
[ "$FAIL" = 0 ]