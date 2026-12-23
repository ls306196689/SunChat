# R-019 决策日志

追加式。格式:`- [D-nnn] YYYY-MM-DD <主题>: 决策…;理由…;放弃…`

## 澄清阶段(clarify)

- [D-001] 2026-12-23 范围裁定(C-1): **/m MobileView + 桌面 ChatView 壳适配同轮纳入**。FR-4/AC-4 生效;风险 R-5 的"壳级限定"缓解适用——FR-4 只做 dvh+vh 回退、无横向滚动、侧栏/顶栏行为不回归,更深交互重构走变更流程。理由: 用户选推荐项;手机直访桌面 `/` 是真实次级场景(核心场景 4),ChatView/App/main.css 的 `100vh` 已被取证(ChatView.vue:767、App.vue:85/91、main.css:14);与 C-2 标准流程裁定自洽(行为面 ≥4 文件)。放弃: 仅 /m MobileView(FR-4 搁置、AC-4 删除、直访场景留 100vh 裁底)。
- [D-002] 2026-12-23 通道裁定(C-2): **标准流程**(init→expand→clarify→requirements→architecture→modules→plan→execute→done),micro 快速通道关闭。理由: C-1 纳入 ChatView ⇒ 行为面 index.html+MobileView+ChatView+App.vue+main.css ≥4 文件,超 micro ≤3 文件判据;两条裁定互为印证。放弃: micro 两文档快道。
- [D-003] 2026-12-23 /m 输入区窄屏策略(C-3): **收缩+低频收纳**。相册/视频/🏃分析 按钮图标化收缩,textarea 保持 flex 主体,发送按钮固定右侧,单行不折行;窄档断点具体值在模块设计定义。理由: 单行保持单手可达与消息列表纵向空间;不引入"更多"溢出菜单的新交互状态机,不折行吃掉列表高度。放弃: "更多"溢出菜单(多一次点击+新状态)、两行换行(输入区变高挤压列表)。
- [D-004] 2026-12-23 设备与浏览器覆盖(C-4): **320–430px 四档 + iOS Safari/Android Chrome 真机**。AC-1 devtools 逐档 320/360/390/430;真机验收 iOS Safari 与 Android Chrome 各一轮;微信内置 webview 仅冒烟不判 PASS/FAIL。理由: 320 覆盖老小屏 Android,430 覆盖 Plus/Max 级宽屏,iOS/Android 为实际使用双平台;风险 R-4(微信/老 webview 支持差异)的覆盖档位就此固定——vh 回退+dvh 双声明兜底。放弃: 微信 webview 完整入验收(真机成本高频低)、仅 390 单档(两头留空)。
- [D-005] 2026-12-23 键盘跟随与横屏(C-5): **FR-3+FR-7 两项都入本轮**,AC-3/AC-8 生效,真机 iOS/Android 各一轮。FR-3 实现 visualViewport 跟随,仅在"已在底部"守卫内滚动跟随(R-6 缓解),可选 evt `ui.kb` 由模块设计定夺;FR-7 至少保证横屏不横向溢出、输入可达。理由: 一次做齐不留尾巴;iOS 键盘吃掉输入框是高频痛点,横屏是扫码/看视频后自然姿势。放弃: 只入键盘跟随(FR-7 留尾巴)、都不入(真机成本最低但两问题保留)。

## 冻结(requirements_confirmed)

- [D-006] 2026-12-23 冻结门禁: **user 确认冻结**("确认冻结(推荐)")。requirements.md 定稿 v3(删待澄清清单节,状态 confirmed),FR-1~FR-7、AC-1~AC-8 全部生效;INDEX 本行登记基线修订"mobile-pair 增量";phase clarify→requirements→architecture。理由: C-1~C-5 五项裁定全部闭环,无派生澄清项,FR-2 窄档断点与 `ui.kb` evt 均明确归模块设计定夺不阻塞冻结。程序: 门禁前 `compliance.sh gate:requirements sunchat/R-019` FAIL=0(五项全 PASS);冻结 question 单独发起未与其他事项混包;quote 于回包后写入。放弃: 无(无退回项)。

## 架构(architecture_confirmed)

- [D-007] 2026-12-23 架构门禁: **user 确认架构**("确认架构(推荐)")。design-change.md 定稿(状态 draft→confirmed):设计定夺 6 条(断点=输入区不做宽度断点/四按钮无条件图标化;键盘跟随=visualViewport feature-detect+80px 底部守卫内跟随+`.mv` 高度修正,无新文件;`ui.kb` evt 入,R-016 diagStep 复用,150px 阈值去重;壳高度四处 `100vh`→双声明回退+`.mv` 补 vh 回退;零新增文件;可测纯函数无→plan 阶段规则 11 单测豁免)+变更清单 8 条(全"兼容",废弃:无)+风险表 R-1~R-7(同步 state.risks)+M9 四类检查+自查①–⑤ 全过审;gates 追加 architecture_confirmed;phase architecture→modules(mobile-pair 新版四节文档)。理由: 唯一受影响模块 mobile-pair 呈现层,会话/发送/上传/诊断契约不动;全部改动 CSS/meta/单组件监听,`git revert` 即整体回滚;OPT-039 产品简化评审通过。程序: 门禁前 `compliance.sh gate:architecture sunchat/R-019` FAIL=0(六项全 PASS:T-STATE-ENUM/T-STATE-1INPROG/T-GATES-NOSKIP/T-COMMIT-RNNN/T-GATE-DOCCLAIM/T-GATE-CONFIRMER);question 单独发起呈现设计定夺+变更清单+风险表;quote 于回包后写入。放弃: 确认但有批注(无批注)、退回修改(无退回项)。

## 模块(modules)

- [D-008] 2026-12-23 设计门禁: **user 整批确认**("整批确认(推荐)")。唯一受影响模块 mobile-pair(纯呈现层,低风险)按 design-phase.md 整批定稿:`modules/mobile-pair.md` r2 四节(对外接口首节可独立阅读,〔R-019〕增量标注;输入区布局契约 44×44/身份保留约束;safe-area 四边补边;气泡媒体 45%+overflow-wrap;壳高度双声明 4 处;键盘跟随定夺 #2 内聚 ≤15 行;ui.kb evt 150px 去重;横屏媒体查询;断点约定=输入区不做宽度断点)+另勘正 design-change #3"3 hidden input"为代码现状 **4 个**(imgInput/videoInput/poseInput/audioInput,:270/272/274/278)。modules[0].design_done=true 生效;模块文档状态 draft→confirmed;gates 追加 design_confirmed;phase modules→plan。理由: 单模块+全改动为 CSS/meta/单组件监听,`git revert` 即整体回滚,整批确认粒度成立(design-phase.md 低风险模块整批选项)。程序: 门禁前 `compliance.sh gate:design sunchat/R-019` FAIL=0(六项全 PASS:T-STATE-ENUM/T-STATE-1INPROG/T-GATES-NOSKIP/T-COMMIT-RNNN/T-GATE-DOCCLAIM/T-GATE-CONFIRMER);question 单独发起(呈现六条契约要点);quote 于回包后写入。放弃: 确认但有批注(无批注)、退回修订(无退回项)。

## 计划(plan)

- [D-009] 2026-12-23 计划门禁: **user 确认计划**("确认计划(推荐)")。plan.md 定稿(状态 pending→confirmed):六步线性步骤表(1 基线核对→2 壳高度双声明→3 viewport meta+safe-area+横屏→4 输入区图标化+气泡媒体→5 键盘跟随+ui.kb→6 全量验收)全量写入 state.steps(pending);AC-1~AC-8 → SA 用例映射无遗漏;OPT-030 破坏性演练 N/A 显式声明(纯 CSS/meta/单组件监听,无后端破坏面);夹具三型①②③齐备(SA 脚本对 step-1 基线快照负对照必红);规则 11 单测豁免三条理由声明(设计定夺 #6 无纯函数/前端无测试框架/requirements 尾部注预告),替代验证=static_assert 命名断言+OPT-011 渲染层 DOM 证据+真机走查;OPT-012 先构建后断言 dist。gates 追加 plan_confirmed;phase plan→execute。理由: 六步覆盖全部 8 条 AC,步骤 2–5 同触 MobileView.vue 线性执行避免冲突,每步独立提交+step-done 节点可断点续跑。程序: 门禁前 `compliance.sh gate:plan sunchat/R-019` FAIL=0(十项全 PASS,含 R007-LEDGER-CONSIST——先经 issue-024 §1 数据侧修复解锁:R-009 风险终态+四份 last_pushed_commit 散文值→真实 SHA,提交 `daa1c89e`);question 单独发起(呈现六步摘要);quote 于回包后写入。放弃: 确认但有批注(无批注)、退回调整(无退回项)。