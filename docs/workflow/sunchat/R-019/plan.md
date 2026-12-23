# sunchat 执行计划

需求: R-019 | 状态: confirmed(plan_confirmed 2026-12-23,user 确认"确认计划(推荐)") | 日期: 2026-12-23

依据: design-change.md(confirmed,D-007)+ modules/mobile-pair.md r2(confirmed,D-008)+ requirements.md v3 冻结(FR-1~FR-7 / AC-1~AC-8)。迭代需求,第 1 步为基线核对步(plan-execute-phase 规则)。

## 步骤表

> 六列:id | 目标 | 模块 | 上下文清单 | 产出 + 验证方式 | 关联风险。
> 纯文档/配置步骤与前端实现步骤的单测豁免见「豁免声明」;静态断言脚本 = 等效单测(逐条断言命名 + FAIL 条件 + 负对照)。

| id | 目标 | 模块 | 上下文清单 | 产出 + 验证方式 | 关联风险 |
|---|---|---|---|---|---|
| 1 | 基线核对:5 个边界文件与模块文档 r2 契约逐条对照,记录改造前基线证据 + 负对照基线(dist 无 `viewport-fit=cover`/无 `ui.kb`;`.mv` 单声明;四处 `100vh` 行号;canary 8–67 行完整;4 hidden input 在位) | mobile-pair(基线) | `R-019/design-change.md`;`R-019/modules/mobile-pair.md` §对外接口;`frontend/index.html`;`frontend/src/pages/MobileView.vue`;`frontend/src/pages/ChatView.vue`;`frontend/src/App.vue`;`frontend/src/assets/main.css` | 产出:`R-019/run-evidence/01-baseline.md` + `run-evidence/baseline-check.sh`(SA-B1~B8 静态断言)+ 负对照记录(`git show HEAD:frontend/index.html` 不含 viewport-fit;dist JS 不含 ui.kb——`npm run build` 后断言)。**验证**:bash baseline-check.sh 全绿(断言面=可执行体:仅 5 个边界源文件 + dist;SA-B1 meta 第 6 行无 viewport-fit / SA-B2 canary 第 8–67 行 send('page.canary' 在位 / SA-B3 `.mv` 仅 100dvh 单声明 / SA-B4 四处 100vh 定位 ChatView .chat-view、App #app、App .app-layout、main.css #app / SA-B5 四 hidden input imgInput/videoInput/poseInput/audioInput / SA-B6 `.mv-btn` padding 8px+13px 字号 / SA-B7 `.mv-imgs img` max-width:140px / SA-B8 负对照 dist 双 absent)。**无代码改动 → docs 提交** | R-1(补边审计起点)/R-2(input 身份清单固化)/R-3(canary 行号基线) |
| 2 | 壳高度双声明(变更清单 #6):四处 `100vh` → `height:100vh; height:100dvh;` + `.mv:286` 补 vh 回退 | mobile-pair(壳适配契约) | `R-019/design-change.md` §设计定夺#4;`R-019/modules/mobile-pair.md` §对外接口·壳适配契约;`frontend/src/pages/ChatView.vue`;`frontend/src/App.vue`;`frontend/src/assets/main.css`;`frontend/src/pages/MobileView.vue`;步骤 1 产出 `run-evidence/01-baseline.md` | 产出:4+1 处双声明改动。**验证**:`run-evidence/static_assert.sh` SA-2 组(扫描面=可执行体,朴素 includes):ChatView/App×2/main.css 四处规则体内 `100vh` 后随 `100dvh` 声明;`.mv` 双声明;`npm run build` 通过;负对照=对 step-1 快照跑 SA-2 须 FAIL | R-4(vh 回退先行)/R-5(壳级限定,不触侧栏交互) |
| 3 | viewport meta + safe-area 补边 + 横屏媒体查询(变更清单 #1/#2/#8):meta 第 6 行 content 增 `viewport-fit=cover`(canary 8–67 不触);`.mv-bar` top 补边;`.mv-in` 补左右;`.mv-list/.mv-mask/.mv-guide` 横档左右;`@media (orientation:landscape)` 顶栏紧凑 | mobile-pair(index.html + MobileView 壳样式) | `R-019/design-change.md` §变更清单#1/#2/#8;`R-019/modules/mobile-pair.md` §对外接口·index.html/safe-area 补边契约/横屏/诊断通道;`frontend/index.html`;`frontend/src/pages/MobileView.vue`;步骤 2 产出(同文件链) | 产出:meta content 扩展 + 补边 CSS + 横屏媒体查询(文件内首个 @media)。**验证**:SA-3 组(扫描面=可执行体):SA-3a index.html 仅第 6 行 content 属性变化、`git diff` 行数=1、canary 段 8–67 逐字节不变(diff 核对);SA-3b `.mv-bar` 含 `safe-area-inset-top`;SA-3c `.mv-in` 含 `safe-area-inset-left`+`right`;SA-3d `@media (orientation: landscape)` 存在且含横向 safe-area;`npm run build` 通过;负对照=step-1 快照 SA-3 须 FAIL | R-1(四边补边审计面)/R-3(仅 content 属性,diff 核对)/R-4(dvh 支持差异由双声明兜底) |
| 4 | 输入区图标化 + 点击目标 + 气泡媒体(变更清单 #3/#4/#5):四按钮无条件图标化 44×44(title/aria-label 保留语义);textarea `flex:1;min-width:0`;发送固定右;`.mv-send/.mv-sel`/新对话 `min-height:40px`;`.mv-imgs img` 140px→45%;`.mv-bub` 补 `overflow-wrap:anywhere`;元素/ref/handler 身份全保留 | mobile-pair(输入区布局契约 + 气泡媒体契约) | `R-019/design-change.md` §变更清单#3/#4/#5;`R-019/modules/mobile-pair.md` §对外接口·输入区布局契约/气泡与媒体契约;`frontend/src/pages/MobileView.vue`;步骤 3 产出(同文件链) | 产出:模板 label 文本改图标 + style 块 CSS(无 DOM 结构/hidden input/ref/handler 增删)。**验证**:SA-4 组(扫描面=可执行体):SA-4a 四按钮含 `min-width:44px`+`min-height:44px`;SA-4b textarea `flex:1`+`min-width:0`;SA-4c `.mv-send/.mv-sel` 含 `min-height:40px`;SA-4d `.mv-imgs img` 含 `45%` 且无 `140px`;SA-4e `.mv-bub` 含 `overflow-wrap:anywhere`;SA-4f 身份保留断言——4 个 hidden input ref 与 5 个 handler 名(onPickImages/onPickVideo/maybePoseGuideThenPick/toggleMic/onPickAudio/send)在模板中仍被引用;`npm run build` 通过;负对照=step-1 快照 SA-4 须 FAIL | R-2(身份保留:只改 label+CSS;排除项仍必红) |
| 5 | 键盘跟随 + `ui.kb` evt(变更清单 #7):onMounted feature-detect `window.visualViewport` → resize(passive)→ (a) `.mv` 内联高度修正 (b) 底部守卫(<80px)内 scrollTop 跟随 (c) `ui.kb` evt 150px 阈值去重;onUnmounted 移除;内聚 MobileView ≤15 行,无新文件/composable | mobile-pair(键盘跟随,内部关键逻辑) | `R-019/design-change.md` §设计定夺#2/#3;`R-019/modules/mobile-pair.md` §内部关键逻辑·键盘跟随 + §对外接口·诊断通道;`frontend/src/pages/MobileView.vue`;`frontend/src/utils/mobileDiag.js`(diagStep 签名);步骤 4 产出(同文件链) | 产出:MobileView script 块键盘跟随逻辑 + onUnmounted 清理。**验证**:SA-5 组(扫描面=可执行体):SA-5a `visualViewport` feature-detect + `resize` passive 监听在位;SA-5b 守卫阈值 `80` 与 `scrollTop = scrollHeight` 跟随在位;SA-5c `ui.kb` 字面量 + 150 阈值去重在位;SA-5d onUnmounted removeEventListener;SA-5e 逻辑行数 ≤15(不含空行注释,wc 复核);`npm run build` 通过;负对照=step-1 快照 SA-5 须 FAIL(dist JS 无 ui.kb) | R-6(底部守卫内写,不加 ref 状态)/R-7(passive+150px 去重) |
| 6 | 全量验收:构建产物静态断言(OPT-012)+ 渲染层证据(OPT-011,四档+横屏 DOM 断言与截图)+ 既有功能回归(AC-7)+ AC-4 前后对照 + 真机走查(用户执行 AC-2/3/7)+ 风险终态 | mobile-pair(全量) | `R-019/design-change.md`;`R-019/modules/mobile-pair.md` §对外接口;`R-019/plan.md`(本文件 §AC→用例映射);`run-evidence/01-baseline.md`~步骤 5 产出;步骤 1–5 的 run-evidence 全部脚本 | 产出:`run-evidence/static_assert.sh`(SA-1~5 汇总+dist 断言)+ `run-evidence/06-acceptance.md` + 截图(DOM/视觉级)。**验证**:①`npm run build` 先构建后断言:dist/index.html 含 `viewport-fit=cover`(朴素 includes);dist JS bundle 含 `ui.kb`(签名唯一;负对照=step-1 记录改造前 absent);②in-app-browser DOM 断言:`/m` 于 320/360/390/430 四档 `document.documentElement.scrollWidth <= window.innerWidth`(AC-1);`.mv-btn/.mv-send/.mv-sel`/新对话 `getBoundingClientRect()` ≥40×40(AC-6);构造 ≥60 字无空格串与宽图,气泡 rect ≤ 容器 100% 且无溢出(AC-5);横屏档同 scrollWidth 断言(AC-8);③AC-7 回归:`/` 与 `/m` 各验一次 page.canary 到达(diag 日志)+ 🏃分析全流程 + 发送/附件/语音/新对话通道走查;④AC-4:`/`(ChatView)768px 档前后对照截图,侧栏/顶栏行为一致;⑤真机(用户):iOS Safari + Android Chrome 各一轮 AC-2/AC-3/AC-7,微信 webview 仅冒烟;⑥`compliance.sh step-done` FAIL=0 | R-1~R-7 终态判定(全部) |

**AC→用例映射(R-003 MUST)**:AC-1 → SA-4b + step-6 四档 scrollWidth 断言;AC-2 → SA-3b/c + step-6 真机 + devtools 读 env(safe-area-inset-bottom) 计算值;AC-3 → SA-5b + step-6 真机 iOS/Android 各一轮;AC-4 → SA-2 + step-6 ChatView 768px 前后对照;AC-5 → SA-4d/e + step-6 长串宽图 DOM 断言;AC-6 → SA-4a/c + step-6 boundingRect 量测;AC-7 → SA-B2(基线 canary 行号)+ SA-3a(diff 仅 1 行)+ SA-3f 身份保留 + step-6 双页 canary 与全通道走查;AC-8 → SA-3d + step-6 横屏 scrollWidth 断言。每条 AC 至少被一步覆盖,无遗漏。

**OPT-030 破坏性演练**:N/A——改动面全部为 CSS/meta/单组件监听与只读验证(DOM 断言/截图/build/真机走查),无后端破坏面、无用户数据写入;真机走查为只读操作。在此显式声明,不建沙箱。

**夹具三型(issue-025)**:①快乐路径——SA-2~5 对新代码断言在位;②失败/负对照——同一 SA 脚本对 step-1 基线快照须 FAIL(签名唯一性:viewport-fit/ui.kb/44px/双声明均为本次改动独有);③排除项仍必红——SA-B2 canary 8–67 不触、SA-3a diff 仅 1 行、SA-4f 四 hidden input+handler 身份保留、既有 `@media (max-width:768px)` 保留(diff 核对)。

## 豁免声明

- **规则 11 单测豁免**(实现步骤 1–6 均不含 vitest 单测):①design-change 设计定夺 #6 裁定"可测纯函数:无"——键盘跟随为 DOM 副作用逻辑,不抽纯函数;②[CODE] `frontend/package.json` scripts 仅 dev/build/preview/lint,无测试框架(无 vitest/jest/@vue/test-utils);③requirements.md 尾部注预告该豁免在 plan 声明。**替代验证**(等效单测):static_assert.sh/baseline-check.sh 逐条命名断言 + FAIL 条件 + 负对照必红(扫描面=可执行体,OPT-029 满足——不扫文档);渲染层证据经 OPT-011(in-app-browser DOM 断言+截图,非仅 HTTP 状态码);真机 AC-2/3/7 用户走查。归档时全量测试摘要 = 后端 pytest 376 基线不涉改动面(抽跑确认)+ 前端 SA 断言全量。
- **OPT-012 构建产物断言**:步骤 6 先 `npm run build` 后断言 dist(不读 src 冒充);断言体用朴素 includes,不用含斜杠路径的正则字面量。

## 依赖顺序图

```
step-1 基线核对 ──→ step-2 壳高度双声明 ──→ step-3 meta+safe-area+横屏 ──→ step-4 输入区+气泡 ──→ step-5 键盘跟随 ──→ step-6 全量验收
```
(线性;step-2~5 同触 MobileView.vue,顺序执行避免同文件冲突;step-6 依赖前全部产出)

## 提交约定

- step-1:`docs(R-019,step-1): 基线核对` + push 节点
- step-2~5:`feat(R-019/step-<id>): <目标>` + push 节点(每步过 `compliance.sh step-done` + pre-push 敏感自检,可折叠)
- step-6:`docs(R-019,step-6): 全量验收证据` + push 节点
- 中间态:`chore(wip)[R-019]` 不 push
- 提交一律 named-file `git add`(工作区有未跟踪的《优化方案-聊天主链路-聊天界面》文档,**永不入提交**)

## 验收对照(对应需求 §验收标准)

| 需求验收项 | 覆盖步骤 |
|---|---|
| AC-1 四档 320/360/390/430 无横向滚动/输入区不挤压/发送可达 | step-3/4(实现)+ step-6(DOM 断言+截图) |
| AC-2 viewport-fit=cover 生效+刘海机不遮挡 | step-3(实现)+ step-6(真机+env() 计算值) |
| AC-3 键盘弹出可见/跟随/收起无残留 | step-5(实现)+ step-6(真机各一轮) |
| AC-4 ChatView ≤768px 高度随地址栏/无横向滚动/不回归 | step-2(实现)+ step-6(前后对照) |
| AC-5 长无空格文本与宽图不溢出 | step-4(实现)+ step-6(DOM 断言) |
| AC-6 可点元素命中区 ≥40×40 | step-4(实现)+ step-6(boundingRect 量测) |
| AC-7 回归:双页 canary+🏃分析+发送/附件/语音/新对话 | step-1(基线)+ step-3/4(身份保留断言)+ step-6(走查) |
| AC-8 横屏不横向溢出、输入可达 | step-3(实现)+ step-6(横屏断言) |

## 自检(plan-execute-phase)

- 步骤无环:线性 1→6。
- 每步验证可独立执行:SA 组按步骤切分,负对照统一用 step-1 快照;build 冒烟逐步可跑。
- 清单外无隐含依赖:step-5 显式列 mobileDiag.js;step-6 列 run-evidence 全部前序产出;无 glob/grep 全仓授权。
- 高危风险均有缓解步骤:R-1(中×中)→ step-3 四边补边+step-6 真机抽查;R-2(中×中)→ step-4 身份保留断言+step-6 AC-7 走查;R-3(低×高)→ step-3 diff 仅 1 行断言+step-6 双页 canary;R-6/R-7 → step-5 守卫+去重断言+step-6 真机流畅度走查;R-4/R-5 → step-2 双声明+壳级限定断言。

## 总结

(归档时填写)

- 产出清单:
- 与验收逐条核对结果(AC-1~AC-8 → 通过证据):
- 全量单测摘要(命令+总数/通过数;豁免面按 §豁免声明):
- 风险终态表(R-1~R-7):
- `## 自我复盘清单`