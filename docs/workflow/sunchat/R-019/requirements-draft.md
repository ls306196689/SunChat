# R-019 需求:聊天界面响应式移动端适配

需求: R-019 | 类型: iteration | 基于: R-014/R-015 mobile-pair(基线),R-016 mobileDiag,R-017 pose-api
状态: draft(待 requirements_confirmed 门禁) | 版本: v2 | 日期: 2026-12-23

## 修订记录
| 版本 | 日期 | 变更 | 触发 |
|---|---|---|---|
| v1 | 2026-12-23 | 初稿(expand):七段扩展 + 日志设计节 + 与历史需求的关系;自洽自查产出 C-1~C-5 | 用户:"聊天界面也要优化一下 需要能自动适应各种手机" |
| v2 | 2026-12-23 | clarify 回写:C-1~C-5 全部裁定(D-001~D-005),FR/AC 挂钩落定,待澄清清单关闭 | 用户澄清答复(五项均选推荐项) |

## 背景
用户从手机扫码(R-014 mobile-pair)进入 `/m` 聊天页,以及部分场景下手机浏览器直接访问桌面
`/` 聊天页。现状取证([CODE] 2026-12-23):

1. **safe-area 失效链**:`frontend/index.html:6` 有 viewport meta 但缺 `viewport-fit=cover`,
   导致 iOS 刘海/Home 指示条设备上 `MobileView.vue:306` 的
   `env(safe-area-inset-bottom)` 解析为 0 → 底部输入栏被 Home 指示条压住。
2. **MobileView 零媒体查询**:`/m` 页全部静态样式(气泡 `max-width:82%`、缩略图 140px、
   输入区 6 个可见子元素单行 flex:相册/视频/🏃分析/麦克风或音频文件/textarea/发送),
   360px 级窄屏上发送按钮与输入框互相挤压;430px 宽屏上留白比例失衡。
3. **ChatView 壳用 `100vh`**(ChatView.vue:767,App.vue:85/91,main.css:14)而非 `dvh`,
   移动浏览器地址栏收放时底部被裁;仅一条 `@media (max-width:768px)`(:953)。
4. **已知伴生缺口**(优化方案文档 M1–M4/P2-7 登记,本需求按需取用,非整体承接):
   键盘弹出跟随、长文本换行、图片按容器比例缩放、点击目标尺寸。

## 与历史需求的关系
- **继承** R-014 mobile-pair:MobileView 契约(壳 bare 渲染、共享会话列表、SSE 发送通道、
  附件≤4/条、语音转写)全部保留;R-015 修订(100dvh 壳适配 + dev 端口提示)保留;
  `design/modules/mobile-pair.md` 为设计锚点,本需求做增量设计(design-change.md)。
- **共存约束**(不得破坏):
  - R-016 mobileDiag:index.html 内联 canary 脚本(先于 Vue mount 运行,sendBeacon→
    `/api/v1/diag/client`)与 mobileDiag 上传通道;index.html 改动只允许动 viewport meta
    行的 content 属性。
  - R-017 pose-api:`/m` 顶栏 🏃 分析按钮、姿态引导遮罩 `.mv-guide`、埋点(evt pose.*)
    与 `maybePoseGuideThenPick` 流程;输入区改造不得移除/重绑丢失该按钮与麦克风按钮。
  - R-012 双写防御、R-011 待发区状态机:仅样式层触碰,逻辑不动。
- **修改**(前端行为面,D-001 裁定含 ChatView 壳):`index.html` viewport meta;`MobileView.vue` 样式与输入区布局;
  `ChatView.vue`/`App.vue` 壳高度单位与 ≤768px 行为(壳级限定,更深交互重构走变更流程,R-5 缓解)。
- **废弃**:无(不删任何历史 FR;mobile-pair "单组件内聚、不 import ChatView 内部件"
  约定继续遵守)。
- **输入而非授权**:`docs/优化方案-聊天主链路-聊天界面-20261223.md`(未跟踪)中 M1–M4、
  P2-7 移动端条目为候选输入;该文档不构成范围,以本稿 FR/边界为准。

## 目标用户
- 单用户本人及其家庭成员:局域网内手机扫码进入 `/m` 聊天。覆盖档位(D-004):
  iOS Safari 与 Android Chrome 真机各一轮验收;微信内置 webview 仅冒烟不判 PASS/FAIL。
- 次级:手机浏览器直接访问桌面 `/` 的用户(ChatView 壳适配覆盖,D-001 纳入)。

## 核心场景
1. **扫码即聊(主场景)**:用户手机(带刘海/Home 指示条,390px 逻辑宽)扫 R-014 二维码进入
   `/m`,底部输入栏完整露出不被手势条遮挡,发送/相册/语音按钮均可单手点按,发图发消息
   与桌面端行为一致。
2. **窄屏不挤压**:360px 级 Android 机上 `/m` 输入区 6 个控件不互相挤压、不溢出屏宽,
   长消息气泡与图片在容器内正确换行缩放。
3. **键盘弹出不吃掉输入框**:在 `/m` 点输入框唤起键盘,textarea 与发送按钮保持可见,
   消息列表滚动跟随,收起后布局复原不残留。
4. **桌面页手机直访**:手机访问 `/`,壳高度随浏览器 UI 收放正确(dvh),无横向滚动,
   侧栏/顶栏行为与桌面一致(壳级深度,D-001 裁定;更深交互重构走变更流程)。

## 功能点
| 编号 | 描述 | 优先级 |
|---|---|---|
| FR-1 | viewport 与 safe-area:index.html viewport meta 增 `viewport-fit=cover`;MobileView 顶/底栏补 `env(safe-area-inset-*)` padding,内容不被刘海/手势条遮挡 | P0 |
| FR-2 | `/m` 输入区窄屏自适应(D-003 策略=收缩+低频收纳):相册/视频/🏃分析 图标化收缩,textarea 保持 flex 主体,发送按钮固定右侧,单行不折行;窄档断点具体值在模块设计定义;360px 级无挤压无溢出 | P0 |
| FR-3 | 键盘弹出行为(D-005 入本轮):visualViewport 跟随,输入框+发送键保持可见,列表滚动跟随(仅"已在底部"守卫内),收起复原 | P1 |
| FR-4 | ChatView/App 壳手机适配(D-001 纳入,壳级限定):`100vh`→`100dvh`(vh 回退),≤768px 无横向滚动,侧栏行为不回归;更深交互重构走变更流程 | P1 |
| FR-5 | 气泡与媒体:长文本 word-break,图片 max-width 按容器百分比(替代 140px 硬编码),缩略图条不溢出 | P2 |
| FR-6 | 点击目标:输入区按钮、会话 `<select>`、新对话等可点元素有效尺寸 ≥40px | P2 |
| FR-7 | 横屏可用(D-005 入本轮):横屏下布局不破,至少不横向溢出、输入可达 | P2 |

## 边界与非目标
**明确包含**:
- `frontend/index.html`(仅 viewport meta 行)、`frontend/src/pages/MobileView.vue`、
  `frontend/src/pages/ChatView.vue`、`frontend/src/App.vue`、`frontend/src/assets/main.css`
  中响应式相关样式;新增样式文件/组件若需要,须在模块设计声明。
- 上述文件的行为面回归验证(canary、🏃分析、发送/附件/语音通道)。

**明确不做**:
- 暗色主题/主题系统(方案文档 M4/P2-7)——样式适配不引入主题变量体系。
- 移动端 markdown 渲染、来源引用、停止生成、会话分页(方案文档 M3 等)——非"适应屏幕"范畴。
- IME 组合输入守卫(M2,useMessageInput.js 的 isComposing 缺陷)——行为缺陷另立项或 micro。
- 桌面端布局重设计、平板专属布局(>768px 桌面观感不变)。
- 原生 App / PWA manifest / 推送。
- R-016 诊断通道改动(canary 只受"不得破坏"保护)。
- `core/video.py` 朝向归一化遗留(INDEX 台账 R-020 候选)。

## 验收标准
| 编号 | 标准(可验证) | 验证方式 |
|---|---|---|
| AC-1 | 320/360/390/430px 四档宽度下 `/m` 无横向滚动、输入区无挤压溢出、发送按钮可达 | devtools 设备模拟逐档截图 + iOS Safari/Android Chrome 真机抽查(D-004 档位) |
| AC-2 | `viewport-fit=cover` 生效:刘海机底部输入栏不被手势条遮挡 | 真机(iPhone 或等效)+ devtools 读 `env(safe-area-inset-bottom)` 计算值 |
| AC-3 | 键盘弹出:textarea+发送键可见,列表滚动跟随,收起无残留空白 | 真机 iOS/Android 各一轮(D-005 已裁入) |
| AC-4 | `/`(ChatView)≤768px:高度随地址栏收放正确,无横向滚动,侧栏/顶栏行为与改造前一致 | devtools 768px 档 + 改造前后对照 |
| AC-5 | 长无空格文本(≥60 字)与宽图在气泡内正确换行/缩放,不溢出屏宽 | devtools 360px 档,构造长文本+大图消息 |
| AC-6 | 输入区/顶栏可点元素命中区域 ≥40×40px | devtools 量测(按钮 bounding box) |
| AC-7 | 回归:改造前后 `/` 与 `/m` 各发一次 `page.canary`(diag 日志到达);🏃分析按钮全流程可用;发送/附件/语音/新对话通道无回归 | diag 日志核对 + 手工通道走查 |
| AC-8 | 横屏:布局不横向溢出、输入可达 | devtools 横屏档(D-005 已裁入) |

前端无测试基建(backend pytest 376 基线不涉及本次改动面)→ 单测豁免预期在 plan 阶段
按规则 11 声明理由,验证以 devtools 模拟 + 真机走查为准;若模块设计引入可测纯函数
(如 safe-area 计算)则补单测。

## 日志设计
纯前端样式/布局需求,不新增后端日志:**复用 R-016 mobileDiag 通道**——index.html 内联
canary 在改动后必须仍于 `/` 与 `/m` 各发一次 `page.canary`(AC-7 即其回归面);
若 FR-3 键盘跟随实现期需要观测,可加一条前端 evt(如 `ui.kb`),在模块设计中定夺,
不强制。

## 待澄清清单
| id | 问题 | 状态 |
|---|---|---|
| C-1 | 范围:仅 `/m` MobileView,还是同时含桌面 ChatView 壳适配(FR-4)? | closed(D-001:/m + ChatView 壳) |
| C-2 | 通道:标准流程还是 micro?(行为面预估 index.html+MobileView+ChatView+App.vue+main.css ≥4 文件) | closed(D-002:标准流程) |
| C-3 | `/m` 输入区窄屏策略:图标化压缩 / "更多"溢出菜单 / 两行换行? | closed(D-003:收缩+低频收纳) |
| C-4 | 设备与浏览器覆盖:最小宽度档位、iOS Safari/Android Chrome/微信 webview 哪些入验收? | closed(D-004:320–430 四档 + iOS/Android 真机,微信仅冒烟) |
| C-5 | FR-3 键盘跟随与 FR-7 横屏是否入本轮(影响 AC-3/AC-8 与真机验收成本)? | closed(D-005:两项都入) |

派生问题:无(五项裁定未产生新澄清项;FR-2 窄档断点具体值、`ui.kb` evt 取舍均明确归模块设计定夺,不阻塞冻结)。

## 决策记录
(全文同步 decisions.md,此处为摘要)
- **D-001**(C-1)范围:/m MobileView + 桌面 ChatView 壳适配同轮纳入;FR-4/AC-4 生效,壳级限定(dvh+vh 回退、无横向滚动、侧栏/顶栏不回归),更深重构走变更流程(R-5 缓解)。
- **D-002**(C-2)通道:标准流程,micro 关闭(行为面 ≥4 文件,超 micro ≤3 判据;与 D-001 互为印证)。
- **D-003**(C-3)/m 输入区:收缩+低频收纳——相册/视频/🏃分析 图标化,textarea 保 flex 主体,发送固定右侧,单行不折行;断点在模块设计定义。放弃溢出菜单与两行换行。
- **D-004**(C-4)覆盖:devtools 320/360/390/430 四档 + iOS Safari/Android Chrome 真机各一轮;微信 webview 仅冒烟不判 PASS/FAIL;R-4 以 vh 回退+dvh 双声明兜底。
- **D-005**(C-5)键盘+横屏:FR-3、FR-7 都入本轮,AC-3/AC-8 生效;FR-3 仅"已在底部"守卫内滚动跟随(R-6 缓解),`ui.kb` evt 由模块设计定夺;FR-7 至少横屏不溢出、输入可达。