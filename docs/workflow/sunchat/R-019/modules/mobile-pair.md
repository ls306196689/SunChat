# 模块: mobile-pair(局域网手机接入)

状态: confirmed(design_confirmed 门禁 2026-12-23,user:"整批确认(推荐)";归档时回写 `design/modules/mobile-pair.md`) | 修订轮次: r2 | 日期: 2026-12-23

## 修订记录

| 版本 | 日期 | 变更 | 触发 |
|---|---|---|---|
| r1 | 2026-09-13 | 初稿:pair/info + SPA 回退 + MobileView bare 壳(会话/发送/附件/语音契约)+ SettingsView 二维码(R-014/R-015) | design/modules/mobile-pair.md 建立 |
| r2 | 2026-12-23 | R-019 响应式增量(变更清单 #1–#8):viewport meta 增 `viewport-fit=cover`;safe-area 四边补边契约;输入区四按钮无条件图标化(44×44 命中区)与单行布局;点击目标 ≥40px;气泡媒体 45%/overflow-wrap;壳高度 `100vh`→vh+dvh 双声明(ChatView/App/main.css/.mv 共 4 处);visualViewport 键盘跟随 + `ui.kb` evt;横屏媒体查询。另:design-change #3 所记"3 hidden input"按代码现状勘正为 **4 个**(imgInput/videoInput/poseInput/audioInput) | R-019 architecture_confirmed(D-007)→ modules |

## 对外接口

> 首节,可独立阅读。R-019 增量以〔R-019〕标注,未标注者为 r1 基线原样保留。

### 配对信息(后端)
- `GET /api/v1/pair/info` → `{code:200, data:{lan_ip:str, port:int, url:str}}`;探测失败=空串;无鉴权。(不变)
- SPA 静态端点(dist 存在时):`GET /`、`GET /m`、`GET /assets/*`;未知非 api 路径回退 `index.html`;api 前缀不劫持。(不变)
- config:`PUBLIC_PORT: Optional[int] = None`。(不变)

### index.html(壳页)
- viewport meta(第 6 行)content 属性:〔R-019〕`width=device-width, initial-scale=1, viewport-fit=cover`——**唯一改动面为 content 属性**;第 8–67 行 R-016 canary 内联脚本不触(AC-7 双页回归)。
- R-016 canary:`send('page.canary','inline-boot')` 等(只受"不得破坏"保护,本模块不改)。

### MobileView.vue(路由 `/m`,bare 壳)
**壳与高度**
- `.mv` 壳高度:〔R-019〕`height: 100vh; height: 100dvh;` 双声明(vh 兜底不支持 dvh 的 webview;`.mv` 现状 :286 仅 `100dvh` 单声明无回退)。
- 〔R-019〕键盘跟随(组件内行为,无新对外接口):`window.visualViewport` 存在时挂 `resize`(passive)→ `.mv` 高度修正 `height = visualViewport.height px`(见 §内部关键逻辑)。

**会话与消息**(不变)
- 会话:GET/POST `/chat/sessions`;`GET /chat/sessions/{id}/messages`(分页 20)。
- 发送:SSE `POST /chat/stream`(fetch ReadableStream 解析 `data:` 帧)。
- 附件:`uploadChatImage`(≤4/条,MAX_IMAGES)+ `uploadVideoFrames`;request.js 封装 + R-012 双写防御 `r?.data?.data?.image_id ?? r?.data?.image_id ?? r?.image_id`。
- 语音:`speechStatus()` 探就绪;可用→ MediaRecorder webm → `transcribeSpeech`;不可用→ `accept="audio/*"` 文件兜底;转写文本回填输入框(确认式,同 R-009)。
- 跑姿分析(R-017):🏃分析按钮 → `maybePoseGuideThenPick`(localStorage `pose_guide_seen` → 引导遮罩或 `poseInput.click()`)→ `analyzeVideoPose`;埋点 pose.pick/pose.ok/pose.fail。

**输入区布局契约**〔R-019 新增,变更清单 #3/#4;D-003 收缩+低频收纳、设计定夺 #1〕
- 可见子元素单行 flex、不折行:相册/视频/🏃分析/麦克风(或音频文件)四按钮 + textarea + 发送。
- 四按钮**无条件图标化**(无宽度断点、无双状态机):`min-width:44px; min-height:44px`(44×44 命中区),`title`/`aria-label` 保留语义;textarea `flex:1; min-width:0` 保主体;发送 `flex:none` 固定右侧。
- 其余可点元素(`.mv-send`/`.mv-sel`/+新对话)`min-height:40px`(AC-6;现状 `.mv-btn:308` padding 8px+13px 字号 ≈33px 高,为缺口)。
- **身份保留约束**(R-2 缓解):4 个 hidden file input(`imgInput` image/* multiple、`videoInput` video/*、`poseInput` video/*、`audioInput` audio/*,:270/272/274/278)与全部 handler(`onPickImages/onPickVideo/maybePoseGuideThenPick/toggleMic/onPickAudio/send`)**不动**,只改 label 文本与 CSS。

**safe-area 补边契约**〔R-019 新增,变更清单 #2/#8;FR-1〕
- 前提:`viewport-fit=cover` 使 `env(safe-area-inset-*)` 在刘海/Home 指示条机非零(非刘海机 env()=0 → 退化为现状值,无副作用)。
- `.mv-bar`(顶栏):`padding-top: calc(10px + env(safe-area-inset-top))`。
- `.mv-in`(底栏):bottom 已有 `env(safe-area-inset-bottom)`(:306 现状),**补左右** `env(safe-area-inset-left/right)`。
- `.mv-list` / `.mv-mask` / `.mv-guide`:横档 `env(safe-area-inset-left/right)`(横屏档承接,见下)。

**气泡与媒体契约**〔R-019 新增,变更清单 #5;FR-5〕
- `.mv-bub`:`max-width:82%` + `word-break:break-word`(现状已有)+ `overflow-wrap:anywhere`(兜长无空格串)。
- `.mv-imgs img`:`max-width: 140px` → **`max-width: 45%`**(气泡容器百分比;`.mv-imgs` 已 flex-wrap);`max-height:140px; object-fit:cover` 保留。

**横屏**〔R-019 新增,变更清单 #8;FR-7〕
- `@media (orientation: landscape)`:`.mv-bar` 紧凑 padding;`.mv-in`/`.mv-list`/`.mv-mask` 横向 safe-area(上条契约的横档承接)。

**断点约定**〔R-019 新增,设计定夺 #1〕
- `/m` 输入区**不做宽度断点**:320/360/390/430 四档行为一致,AC-1 一次成立;横向差异只由 orientation 媒体查询承接。

**诊断通道**〔R-016 + R-019〕
- `diagInit('/m')`、`diagStep` 简写 `diag`(现状已有,不变)。
- 〔R-019〕新增 evt `ui.kb`:`diag('ui.kb', {state:'open'|'close', h:Math.round(visualViewport.height)})`,150px 阈值去重(见 §内部关键逻辑)。

### 壳适配契约(ChatView / App / main.css)〔R-019 新增,变更清单 #6;FR-4;D-001 纳入〕
- 四处 `100vh` → 双声明 `height:100vh; height:100dvh;`:`ChatView.vue:767 .chat-view`、`App.vue:85 #app`、`App.vue:91 .app-layout`、`main.css:14 #app`。
- ≤768px 无横向滚动:实现期走查,若溢出仅允许**壳层** `overflow-x:hidden`(不触侧栏/顶栏交互,R-5 缓解)。
- 既有 `@media (max-width:768px)`(ChatView.vue:953)保留,不新增宽度档位。
- bare 渲染(R-015,不变):`App.vue` `route.path==='/m'` → `<router-view v-if="bare" />`,无 Sidebar/HeaderBar。

### SettingsView(不变)
- 「手机接入」:`qrCodeUrl` 取 `pair/info` 的 `data.url`;`qrcode.vue` 渲染。

## 能力说明

- **提供**:
  - 扫码即用:单端口同源,LAN 内手机无需配置直达 `/m`。
  - 移动收发全通道:文本/图片(≤4/条)/视频帧/语音转写/跑姿分析/SSE 流式回复;失败整条重发。
  - 〔R-019〕单手可达:四按钮图标化 44×44 命中区、发送固定右侧、可点元素 ≥40px。
  - 〔R-019〕安全区适配:刘海/Home 指示条不遮挡顶栏与输入栏(viewport-fit=cover + 四边补边)。
  - 〔R-019〕键盘不吃框:visualViewport 跟随 + `.mv` 高度修正 + 底部守卫内滚动跟随;`ui.kb` evt 观测面。
  - 〔R-019〕窄屏/横屏:320–430 四档无挤压无横向溢出;横屏布局不破、输入可达。
  - 〔R-019〕壳高度随地址栏收放(dvh,vh 回退);长文本与宽图不溢出屏宽。
- **不提供**:
  - (基线)账户/配对绑定(单用户)、消息推送、知识库/记忆管理 UI、桌面专属功能。
  - (R-019 新增不提供)主题系统、移动端 markdown 渲染/来源引用/停止生成/会话分页、IME 组合输入守卫(M2 另立项)、平板专属布局、PWA/manifest、输入区宽度断点(无条件图标化,无平行状态机)、新文件/新 composable(键盘跟随内聚 MobileView)、R-016 诊断通道改动(canary 只受保护)。

## 内部关键逻辑

**(基线,不变)**
- LAN IP 探测:`socket(AF_INET, SOCK_DGRAM).connect(("8.8.8.8", 80))` + `getsockname()`(无真实发包;异常→空串;不枚举网卡)。
- SPA 回退:注册序在 api 路由之后,catch-all 排除 api 前缀。
- MobileView 单组件内聚:不 import ChatView 内部件;附件重试=整条重发;SSE 解析按 `\n\n` 切帧 + TextDecoder 半帧缓存 + error 帧保留输入。

**〔R-019 新增〕**
- **键盘跟随**(定夺 #2,内聚 MobileView,≤15 行,无新 composable):
  - `onMounted` feature-detect `window.visualViewport` → 存在则挂 `resize`(**passive**);`onUnmounted` 移除。
  - (a) 高度修正:`.mv` 内联 `height = visualViewport.height px`——兜底老 iOS/微信 webview 无 dvh 键盘收缩。
  - (b) 滚动跟随:仅当列表"已在底部"(`scrollHeight - scrollTop - clientHeight < 80`)时 `scrollTop = scrollHeight`;只写 scrollTop、不新增 ref 状态,与既有 `scrollBottom()`(nextTick 后置底)不冲突(R-6 缓解)。
  - (c) `ui.kb` evt:模块级记录上次 height,变化 **≥150px** 才发一次 `diag('ui.kb', {state, h})`(缩小→`open`,恢复→`close`),防连续 resize 刷屏(R-7 缓解);仅去重时间戳/上次值,无新状态机。
- **safe-area 生效链**:`viewport-fit=cover`(index.html meta)→ `env(safe-area-inset-*)` 非零 → 各边 `calc()` padding 补边;非刘海机 env()=0 → padding 值退化为现状,零副作用。
- **壳高度双声明**:vh 在前、dvh 在后——不支持 dvh 的 webview 忽略第二行用 vh(现状);支持 dvh 的浏览器用 dvh 随地址栏收放(R-4 缓解)。
- **图标化**:仅改 label 文本(文字→图标/emoji)与 CSS 尺寸;DOM 结构、hidden input、ref、handler 身份全保留(R-2 缓解);`title`/`aria-label` 承载语义。
- **气泡 45%**:`.mv-imgs img` 相对 `.mv-bub` 容器宽度百分比;缩略图条已 flex-wrap,任意档不溢出;`.mv-bub` 补 `overflow-wrap:anywhere` 兜长无空格串(现状仅 word-break:break-word)。

## 依赖

| 模块 | 使用的接口名 | 其文档 |
|---|---|---|
| chat/speech 通道(既有) | `/chat/stream`、`/chat/images`、`/chat/video/frames`、`/speech/transcribe`、`speechStatus`、`uploadChatImage`、`uploadVideoFrames`、`chatImageUrl` | design/modules/chat-image.md、design/modules/speech-in.md |
| observability | RequestLogMiddleware / log_event(自动穿透,无显式调用) | design/modules/observability.md |
| mobileDiag(R-016) | `diagInit` / `diagStep` / `diagError` / `newReqId`(`ui.kb` evt 复用) | `frontend/src/utils/mobileDiag.js`(R-016 active,无独立模块文档) |
| pose-api(R-017) | `analyzeVideoPose`、`maybePoseGuideThenPick` 流程(🏃分析按钮,输入区改造不得丢失) | R-017(active,无基线修订) |