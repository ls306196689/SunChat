# R-019 设计变更:聊天界面响应式移动端适配

需求: R-019 | 基线: `docs/workflow/sunchat/design/`(overview.md「memory-retrieval-opt 总体架构」draft r1 2026-09-06,经 R-014/R-015 mobile-pair 模块扩充) | 状态: confirmed(architecture_confirmed 门禁 2026-12-23,user:"确认架构(推荐)")

## 修订记录
| 版本 | 日期 | 变更 | 触发 |
|---|---|---|---|
| r1 | 2026-12-23 | 初稿(architecture):变更清单 7 条、受影响模块索引、风险节(同步 state.risks R-1~R-7)、M9 四类检查、断点/`ui.kb`/键盘跟随三项定夺 | R-019 requirements_confirmed(D-006)→ architecture 相位 |

## 设计定夺(模块设计阶段前锁定)

1. **断点(D-003 延后项)**:`/m` 输入区**不做宽度断点**——MobileView 仅在手机档渲染
   (`App.vue` bare 路由),相册/视频/🏃分析/麦克风四按钮**无条件图标化**(44×44 命中区,
   `title`/`aria-label` 保留语义),textarea 保 flex 主体,发送固定右侧。理由:避免
   "宽档文字/窄档图标"双状态机(OPT-039:不为完整性引入平行状态);320–430 四档行为一致,
   AC-1 一次成立。横向差异只由 `@media (orientation: landscape)` 承接(FR-7:横向
   safe-area 补边 + 顶栏紧凑);ChatView 侧沿用既有 `@media (max-width:768px)` 不新增档位。
2. **键盘跟随(FR-3)**:MobileView `onMounted` feature-detect `window.visualViewport`:
   存在则挂 `resize`(passive)监听 → (a) `.mv` 高度修正 `height = visualViewport.height px`
   (兜底老 iOS/微信 webview 无 dvh 键盘收缩,现状 `.mv:286` 只有 `100dvh` 单声明无回退);
   (b) 滚动跟随——仅当列表"已在底部"(`scrollHeight - scrollTop - clientHeight < 80`)
   时 `scrollTop = scrollHeight`(R-6 缓解,与既有 `scrollBottom()` 不冲突:跟随只写
   scrollTop,不新增状态)。`onUnmounted` 移除监听。**不引入新文件/新 composable**(逻辑
   ≤15 行,内聚在 MobileView 单组件,遵守 mobile-pair"单组件内聚"约定)。
3. **`ui.kb` evt(需求日志设计节延后项)**:**入**。复用 R-016 已 import 的 `diagStep` 通道,
   键盘开/合各发一次 `diag('ui.kb', {state:'open'|'close', h:Math.round(visualViewport.height)})`
   (以 150px 阈值去重,避免连续 resize 刷屏);R-6 跳动与 R-4 支持差异的观测面由此而来。
4. **壳高度(FR-4)**:四处 `100vh` 全部改**双声明回退**(`height:100vh; height:100dvh;`,
   前者兜底不支持 dvh 的 webview,R-4 缓解):`ChatView.vue:767 .chat-view`、
   `App.vue:85 #app`、`App.vue:91 .app-layout`、`main.css:14 #app`;`.mv:286` 同法补 vh
   回退。≤768px 无横向滚动:实现期走查,若溢出仅允许在壳层加 `overflow-x:hidden`
   (壳级限定,不触侧栏/顶栏交互,R-5 缓解)。
5. **新增文件**:无。全部改动落在既有 5 文件(需求边界"明确包含"清单内),不新增样式
   文件/组件/composable。
6. **可测纯函数**:无(键盘跟随为 DOM 副作用逻辑,不抽纯函数)→ plan 阶段按规则 11
   声明单测豁免,验证以 devtools 四档 + 真机走查 + AC-7 回归为准。

## 变更清单(相对基线)

| # | 动作 | 对象(模块/接口) | 内容 | 触发 FR | 关联历史 | 兼容性 |
|---|---|---|---|---|---|---|
| 1 | 修改 | `index.html` viewport meta(第 6 行 content 属性) | 增 `viewport-fit=cover`;仅动 content 属性,内联 canary(8–67 行)不触 | FR-1 | R-014 建仓页壳;R-016 canary 共存约束 | 兼容(meta 属性扩展,canary 先于 mount 不受影响;AC-7 双页回归) |
| 2 | 修改 | `design/modules/mobile-pair.md` §MobileView 壳与样式契约 | 安全区补边(`.mv-bar` top、`.mv-in` bottom+左右、`.mv-mask/.mv-guide` 横档、`.mv-list` 横档) | FR-1 | R-015 100dvh 壳适配;R-1 风险审计面 | 兼容(仅 CSS padding;`.mv-in` 底边现状已有,补其余三边) |
| 3 | 修改 | `MobileView.vue` 输入区布局(模板 `.mv-in` :269–280) | 相册/视频/🏃分析/麦克风四按钮图标化(44×44,`title` 保留语义);textarea `flex:1;min-width:0`;发送固定右;单行不折行;**元素/ref/handler 身份全保留**(R-2 缓解:只改 label 文本与 CSS) | FR-2 | R-014 相册/语音;R-017 🏃分析+`maybePoseGuideThenPick`(:273);D-003 策略 | 兼容(无 API/通道变化;3 个 hidden input 与 `imgInput/poseInput/videoInput/audioInput` ref 不动) |
| 4 | 修改 | `MobileView.vue` 点击目标样式 | `.mv-btn/.mv-send/.mv-sel` `min-height:40px`;图标按钮 `min-width:44px`(现状 `.mv-btn` 13px 字号+8px padding ≈33px 高,AC-6 缺口) | FR-6 | R-014/R-017 全部输入区按钮 | 兼容(纯样式) |
| 5 | 修改 | `MobileView.vue` 气泡与媒体 | `.mv-imgs img` `max-width:140px`(:297)→ `max-width:45%`(气泡容器百分比,`.mv-imgs` 已 flex-wrap);`.mv-bub` 已有 `word-break:break-word` 补 `overflow-wrap:anywhere` 兜长无空格串 | FR-5 | R-014 图片消息通道 | 兼容(纯样式;缩略图条不溢出) |
| 6 | 修改 | 壳高度单位:`ChatView.vue:767`、`App.vue:85/91`、`main.css:14`、`MobileView.vue:286` | `100vh`→双声明 `100vh;100dvh`(共 4 处 + `.mv` 补回退) | FR-4 | R-015 bare 壳;R-4 webview 支持差异 | 兼容(vh 回退先行;桌面 >768px 观感不变,AC-4 前后对照) |
| 7 | 新增 | `MobileView.vue` 键盘跟随逻辑(组件内,无新文件) | visualViewport feature-detect + resize(passive)→ `.mv` 高度修正 + "已在底部"守卫内滚动跟随 + `ui.kb` evt(150px 阈值去重);onUnmounted 移除 | FR-3 | R-016 diag 通道复用;R-6 跳动缓解;D-005 裁定 | 兼容(feature-detect 缺失即退化现状;监听只读 viewport+写 scrollTop/height) |
| 8 | 新增 | `MobileView.vue` 横屏媒体查询 | `@media (orientation:landscape)`:`.mv-bar` 紧凑 padding、`.mv-in/.mv-list/.mv-mask` 横向 safe-area(`env(safe-area-inset-left/right)`) | FR-7 | R-1 补边审计 | 兼容(仅横屏生效) |

废弃:无(不删任何历史接口/契约;mobile-pair"单组件内聚、不 import ChatView 内部件"约定继续遵守)。

## 受影响模块新版设计

| 模块 | 新版文档 | 替换基线 |
|---|---|---|
| mobile-pair(MobileView 壳与样式契约 + 键盘跟随) | `R-019/modules/mobile-pair.md`(modules 相位产出,四节模板) | `design/modules/mobile-pair.md`(v1 r1 2026-09-13;归档时回写) |
| overview 壳高度约定(附注) | 不单独出新版文档——#6 双声明约定随 mobile-pair 新版 §对外接口"壳适配"条记载,归档回写 overview 约定节(如有) | `design/overview.md`(draft r1 2026-09-06) |

其余基线模块(chat-image/speech-in/observability/weather-core 等)接口与文档**不动**:
R-016 diag 通道、R-012 双写防御、R-011 待发区状态机仅受"不得破坏"保护,样式层触碰。

## 设计自查(design-phase ①–⑤)

- ① 职责一句话:本变更只有一个受影响模块 mobile-pair 的**呈现层**(MobileView 壳/输入区/
  媒体样式 + 键盘跟随),会话/发送/上传/诊断契约全部不动。
- ② 去掉任一改动:去掉 #7 键盘跟随 → FR-3/AC-3 缺(老 webview 键盘吃输入框回归);
  去掉 #6 → FR-4 地址栏裁底回归;其余各条对应单一 FR,无冗余。
- ③ 无"被依赖又无对外价值"的模块:无新增模块/文件,#7 内聚于 MobileView。
- ④ 每条变更均指认触发 FR 与受影响历史接口(变更清单列)。
- ⑤ OPT-039 产品简化评审:**用户价值**——单手可达、键盘不吃框、刘海不遮挡,直接对应
  核心场景 1–4;**工程简单**——无条件图标化(无双状态机)、零新文件、零新依赖、零后端
  改动;**可撤销/回滚**——全部为 CSS/meta/单组件监听,`git revert` 即整体回滚,无迁移、
  无持久状态;**不引入平行状态机**——键盘跟随只有"底部守卫内跟随"一条路径,无新 ref 状态
  (仅模块级去重时间戳);**最小闭环**——#1/#2/#3 即主场景(扫码即聊+窄屏不挤压)最小集,
  其余 FR 为增量。

## 风险(同步 state.risks;架构门禁评审)

| id | 描述 | 概率 | 影响 | 缓解措施 | 状态 |
|---|---|---|---|---|---|
| R-1 | `viewport-fit=cover` 副作用:内容延伸到刘海/手势条区,补边不全则新遮挡(取证:仅 `.mv-in:306` 有 bottom 补边;`.mv-bar`/`.mv-mask`/`.mv-guide`/`.mv-list` 未补) | 中 | 中 | 变更清单 #2/#8 四边补边;刘海机真机抽查(AC-2) | open |
| R-2 | 输入区改造丢 R-017 🏃分析/麦克风/R-014 相册按钮的事件绑定或 ref | 中 | 中 | #3 只动 label 文本与 CSS,元素/ref/handler 身份保留(3 hidden input+4 ref 清单已列);AC-7 全通道走查 | open |
| R-3 | index.html viewport meta 行改动误伤相邻 R-016 canary 内联脚本 | 低 | 高 | #1 只改第 6 行 content 属性;diff 核对;AC-7 `/` 与 `/m` 各验一次 `page.canary` | open |
| R-4 | dvh/visualViewport 在微信 webview 与老 Android webview 支持差异 | 中 | 低 | #6 vh 回退+dvh 双声明;#7 visualViewport feature-detect 缺失即退化现状;D-004 档位固定(320–430+iOS/Android 真机,微信仅冒烟) | open |
| R-5 | ChatView 壳适配范围蔓延到侧栏/顶栏交互重构 | 中 | 中 | #6 壳级限定(双声明+至多 `overflow-x:hidden`);更深走变更流程(D-001/R-5 缓解) | open |
| R-6 | 键盘跟随与既有 `scrollBottom`/滚动跟随逻辑冲突致跳动 | 中 | 低 | #7 仅"已在底部"(<80px)守卫内写 scrollTop,不新增状态;`ui.kb` evt 观测;真机 iOS/Android 各一轮(AC-3) | open |
| R-7 | (本架构相位新增)visualViewport resize 高频触发致 DOM 写抖动/`ui.kb` evt 刷屏 | 低 | 低 | #7 passive 监听 + 150px 阈值去重 + 守卫内才写;真机走查流畅度 | open |

### M9 四类检查(架构相位)
- **技术**:dvh/visualViewport/safe-area 支持差异 → R-4/R-6/R-7 在册,#6/#7 回退与
  feature-detect 缓解。
- **依赖**:零新增依赖(纯 CSS `env()`/`min()` + 原生 `window.visualViewport`)——
  低风险占位,无新增项。
- **性能**:键盘 resize 高频写 DOM → R-7 在册(passive+阈值去重+守卫内写)。
- **安全**:纯前端样式/布局,无新输入面、无后端/鉴权/存储改动;index.html 仅 meta
  属性扩展,canary 只受保护不被改逻辑 → 无新增项(低风险占位)。

## 测试约定(承接基线 overview §测试约定)
后端 pytest 376 基线不涉及改动面;前端无测试基建 → 规则 11 单测豁免在 plan 阶段声明
(无新增可测纯函数,见定夺 #6)。验证面:devtools 320/360/390/430 四档 + 横屏档(AC-1/5/6/8)
+ iOS Safari/Android Chrome 真机各一轮(AC-2/3/7)+ AC-7 双页 canary 与全通道回归 +
AC-4 ChatView 前后对照。