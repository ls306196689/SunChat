# R-019 step-6 全量验收

需求: R-019 | 步骤: step-6(全量验收) | 日期: 2026-12-24
被测: `de0310a3`(step-5 后 HEAD)+ 其后 dist(先 `npm run build` ✓ 再断言)
渲染层工具: in-app-browser(Qoder 内置 Browser,iframe 同源 harness,OPT-011 DOM 级)

## ① 构建产物静态断言(OPT-012,朴素 includes)

| 断言 | 结果 |
|---|---|
| `frontend/dist/index.html` 含 `viewport-fit=cover` | ✓ grep -c = 1 |
| dist JS bundle 含 `ui.kb`(签名唯一) | ✓ `assets/index-e0qfYpGQ.js` grep = 1 |
| 负对照:step-1 基线 dist 双 absent | ✓ 01-baseline.md §2 SA-B8(改造前 build 断言) |

`static_assert.sh` 全量:SA-2a~2d + SA-3a~3d + SA-4a~4f + SA-5a~5e = **19 项 worktree FAIL=0**;负对照 97ba244a FAIL=17(SA-4f 身份保留、SA-5e 行数两条按夹具③设计双向绿)。

## ② 渲染层 DOM 断言(iframe harness,:8000 后端 serve dist)

harness = `sa6-harness.html`(6 iframe:320/360/390/430 竖屏 + 844×390 横屏 + 768×1024 ChatView)。

**AC-1 四档无横向滚动**(scrollWidth ≤ innerWidth):

| 档 | innerW | scrollW | 判定 |
|---|---|---|---|
| 320 | 320 | 320 | ✓ |
| 360 | 360 | 360 | ✓ |
| 390 | 390 | 390 | ✓ |
| 430 | 430 | 430 | ✓ |

**AC-6 命中区 ≥40×40**(320 档量测):四按钮(相册/视频/🏃/麦克风)**44×44** ✓;`.mv-send` 58×40 ✓;`.mv-sel` 154×40 ✓;+新对话 69×44 ✓;textarea 36px 宽可见可达(flex 主体)✓。

**AC-5 长无空格串+宽图**(320 档注入 80 字无空格串 + 2000px 宽 SVG):`.mv-bub` 238px 不溢出(bubFits=true,docScrollW 恒 320);注入元素带 scoped `data-v-add51c1c` 后 computed `max-width: 45%` 生效,2000px 图渲染为 95px ✓。(首次注入缺 scoped 属性量得 2000px——量测工件,补属性复测修正。)

**AC-8 横屏**(844×390):scrollW 844=innerW ✓;`matchMedia('(orientation: landscape)')` = true;`.mv-bar` computed padding-top = **4px**(媒体查询紧凑档生效,基线规则为 10px+env);`.mv-in`/textarea/`.mv-send` 全部可见于视口内 ✓。

**AC-4 ChatView 768 前后对照**:after(768×1024)scrollW=768=innerW 无横向滚动,侧栏/顶栏正常渲染;before 对照(:4174 worktree 97ba244a 构建,vite preview)同档亦无横向滚动、行为一致——dvh 收益在 iframe 内不可显影(无地址栏收放),实质证据=SA-2 双声明断言 + 真机 AC-4 走查。**对照增量**:before 档 `.mv-btn` 37px / `.mv-sel` 31px / `.mv-send` 37px 全数 <40(缺口实证)vs after 44/40/40;before CSS `max-width:140px` 在位 vs after 45%。

## ③ AC-7 回归(运行时走查)

| 通道 | 证据 | 判定 |
|---|---|---|
| /m canary | reload 后 POST `/api/v1/diag/client` ×4 均 200(sendBeacon ping) | ✓ |
| / canary | 导航 `/` 后累计 diag POST ×7 均 200 | ✓ |
| 新对话 | 点击 +新对话 → POST `/api/v1/chat/sessions` 200 | ✓ |
| 发送(SSE) | textarea 回填+发送 → POST `/api/v1/chat/stream` **200**,SSE 解析渲染(rows 0→2,输入框清空) | ✓ |
| 图标语义 | AX 快照:四按钮 name/description=相册/视频/跑步姿态分析/麦克风(title/aria-label 承载) | ✓ |
| 🏃分析/附件/语音 | 需真机(视频选取+MediaPipe+麦克风)→ 用户走查清单 | 待真机 |

⚠ 观察项(非 R-019 回归):发送回复渲染 `⚠️ 404 Client Error: Not Found for url: http://localhost:11434/api/chat`——后端 Ollama 端点配置指向 :11434(本机栈在 :11435),错误帧按 R-014 设计正常渲染。R-019 未触 store/send/SSE 任何一环。登记为环境侧观察项。

## ④ 截图存档

in-app Browser 截图需面板可见(`NATIVE_BROWSER_VIEWPORT_UNAVAILABLE`,activate() 不解锁);DOM 断言层已齐(OPT-011 DOM 级成立)。**截图待用户打开 Browser 面板后补拍** before/after 两帧(路径 `run-evidence/screenshots/06-{before,after}-*.png`)。

## ⑤ 真机走查清单(用户,D-004 覆盖档)

- [ ] iOS Safari 一轮:AC-2(刘海/Home 条不遮挡,顶栏/输入栏补边)+ AC-3(键盘弹出输入框可见、列表跟随、收起无残留)+ AC-7(🏃分析全流程/相册附件/语音转写/发送/新对话)
- [ ] Android Chrome 一轮:同上三项
- [ ] 微信 webview:仅冒烟(不判 PASS/FAIL)
- [ ] AC-4 真机:`/` 直访,地址栏收放高度跟随、无横向滚动

## ⑥ 风险终态(R-1~R-7)

| 风险 | 终态 | 依据 |
|---|---|---|
| R-1 safe-area 补边不全 | **mitigated** | SA-3b/c/d + 横屏 MQ 四边补边齐;真机刘海机抽查归 AC-2 用户清单 |
| R-2 输入区改造丢身份 | **mitigated** | SA-4f 双向绿 + 运行时新对话/发送走查 200;🏃/麦克风余真机确认 |
| R-3 meta 误伤 canary | **closed** | SA-3a diff 仅 1 行 + canary 8–67 逐字节一致 + 双页 canary 200 |
| R-4 dvh/webview 差异 | **mitigated** | 双声明+feature-detect 退化;真机/微信冒烟兜底(用户) |
| R-5 壳适配范围蔓延 | **closed** | 壳面 diff 4 文件 +6/−1,零侧栏/顶栏交互改动 |
| R-6 滚动跟随冲突 | **mitigated** | 守卫 <80 仅写 scrollTop;真机流畅度归 AC-3 |
| R-7 resize 刷屏 | **mitigated** | passive+150px 去重断言;真机走查流畅度 |

## AC→通过证据汇总

AC-1 ②四档表;AC-2 SA-3b/c + 真机(用户);AC-3 SA-5b + 真机(用户);AC-4 ②768 前后对照 + 真机(用户);AC-5 ②注入断言;AC-6 ②rect 量测;AC-7 ③走查(canary/新对话/发送 ✓,🏃/附件/语音真机);AC-8 ②横屏断言。**8/8 有证据或明确归用户真机项,无遗漏。**