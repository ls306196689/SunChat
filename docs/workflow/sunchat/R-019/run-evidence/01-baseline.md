# R-019 step-1 基线核对

需求: R-019 | 步骤: step-1(基线核对,迭代需求固定步) | 日期: 2026-12-24
基线参照: HEAD `c67f9692`(5 个边界源文件自 9 月 R-014~R-017 时代未变;plan_confirmed 回写 `1f331735` 仅动 docs)

## 1. 契约对照(模块文档 r2 §对外接口 ↔ 代码现状)

| r2 契约项 | 文档声称 | 代码现状 | 判定 |
|---|---|---|---|
| index.html meta 第 6 行 | 无 viewport-fit | `:6 <meta name="viewport" content="width=device-width, initial-scale=1.0" />` | 一致 |
| R-016 canary 第 8–67 行 | 不触(只受保护) | `:8` `<!-- R-016: 内联诊断 canary…` 起,`:34` `send('page.canary', 'inline-boot')`,`:67` `</script>` | 一致 |
| `.mv` 高度 | `:286` 仅 `100dvh` 单声明无回退 | `:286 .mv { … height: 100dvh; … }`;MobileView 全文件 0 处 `100vh` | 一致 |
| 壳高度四处 100vh | ChatView:767 / App:85 / App:91 / main.css:14 | `ChatView.vue:767 .chat-view{height:100vh}`;`App.vue:85 #app`;`App.vue:91 .app-layout`;`main.css:14 #app` | 一致 |
| 输入区四按钮+textarea+发送 | 单行 flex,`.mv-btn:308` padding 8px+13px 字号 ≈33px 缺口 | `:269/271/273/275-277` 四按钮 + `:279` textarea + `:280` 发送;`:308 .mv-btn{padding:8px 10px;font-size:13px}` | 一致 |
| 4 hidden file input | imgInput/videoInput/poseInput/audioInput `:270/272/274/278` | 四处 `ref="…" type="file" … hidden`,accept 分别 image/*(multiple)/video/*/video/*/audio/* | 一致 |
| handler 身份 | onPickImages/onPickVideo/maybePoseGuideThenPick/toggleMic/onPickAudio/send | 模板 `:270/272/273/276/278/279-280` 全部在引用;`:273` 🏃分析→maybePoseGuideThenPick(R-017)在位 | 一致 |
| safe-area 现状 | `.mv-in:306` 仅 bottom 补边 | `:306 padding: 8px 10px calc(8px + env(safe-area-inset-bottom))` | 一致 |
| 气泡媒体 | `.mv-bub:294` 82%+word-break 无 overflow-wrap;`.mv-imgs img:297` max-width:140px | `:294`/`:297` 逐字一致 | 一致 |
| 横屏 | 文件内零 @media | MobileView 0 个 @media;ChatView 唯一 `:953 @media (max-width: 768px)` | 一致 |
| 诊断通道 | diag 简写 + 无 ui.kb | `:13 const diag = diagStep`;全文件无 `ui.kb` 字面量 | 一致 |

design-change #3 勘正项(3→4 hidden input):代码现状确为 4 个,r2 勘正成立。

## 2. SA-B1~B8 静态断言(baseline-check.sh)

先 `npm run build`(✓ built in 6.21s,基线 dist)后断言(OPT-012)。回执:

```
[PASS] SA-B1 meta:6 无 viewport-fit
[PASS] SA-B2 canary 8–67 在位
[PASS] SA-B3 .mv 100dvh 单声明
[PASS] SA-B4 四处 100vh 定位
[PASS] SA-B5 四 hidden input
[PASS] SA-B6 .mv-btn padding 8px+13px
[PASS] SA-B7 .mv-imgs img max-width:140px
[PASS] SA-Bx 排除项:ChatView 768 唯一/MobileView 零 @media
[PASS] SA-B8 dist/index.html 无 viewport-fit
[PASS] SA-B8 dist JS 无 ui.kb
— baseline-check @ sunchat/R-019 step-1: FAIL=0
```

扫描面=可执行体(5 边界源文件+dist),朴素 includes/grep,不扫文档(OPT-029/OPT-012)。

## 3. 负对照基线(夹具②锚点)

- 负对照参照 = 本步提交后的源码快照(`git show <step-1 commit>:<file>`)。
- step-2~5 的 static_assert.sh 各组(SA-2 双声明 / SA-3a meta 单行 diff+canary 逐字节 / SA-4 44px+身份保留 / SA-5 visualViewport+ui.kb)对本快照 MUST FAIL——签名唯一性:viewport-fit、ui.kb、44px、双声明、overflow-wrap 均为本次改动独有,改造前全 absent(本文件 §1/§2 已逐条记录基线 absent 证据)。
- 夹具③排除项已固化:SA-B2 canary 8–67 行号、ChatView `:953` 768 媒体查询、四 hidden input+handler 身份、MobileView 零 @media(step-3 将引入首个)。

## 4. 结论

5 个边界文件与模块文档 r2 契约 **11/11 一致**,零偏差;基线证据 + 负对照锚点齐备,step-2 可开工。风险 R-1(补边审计起点)/R-2(input 身份清单固化)/R-3(canary 行号基线 8–67)取证落档。