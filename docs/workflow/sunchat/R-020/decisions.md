# R-020 决策日志

追加式。格式:`- [D-nnn] YYYY-MM-DD <主题>: 决策…;理由…;放弃…`

## 扩展阶段(expand)

- [D-020-001] 2026-12-24 立项方向: **在 SunChat 后端补一条 OpenAI 兼容通道,复用 :11435 的 local-llm-manager**。理由: 2026-12-23 评估给出 4 项后续建议,用户明示选择"1. 补兼容通道";A-1 取证进一步证明"改 URL"不可行(:11435 无 `/api/tags`、`/api/show`,A-1/E6,E7,E8),兼容通道是必需实现而非可选优化。放弃: 往 :11434 的空库存 Ollama 里塞模型(用户否决,且与既有 `local-llm-manager` 统一管理模型的方式重复)。
- [D-020-002] 2026-12-24 需求类型: **iteration**,基于 R-001(调用路与 SSE 契约)、R-006(超时与降级)、R-008(图片对话)、R-013(日志体系)。理由: 本次不引入新的用户可见功能,是在既有对话主链路下方增加第二条传输实现,并要求既有行为在切回 Ollama 时逐字段不变(AC-3);"与历史需求的关系"节逐条引用上述 ID。放弃: feature(无新增用户可见能力)、bugfix(不止修 `LLM_API_URL` 一处,含通道抽象与新传输实现)。
- [D-020-003] 2026-12-24 流程通道: **标准流程**(expand→clarify→requirements→architecture→modules→plan→execute),micro 快速通道关闭。理由: micro 准入四条须全部满足,本次至少三条不满足——① 行为面文件超 3 个(`core/llm.py`、`core/model_manager.py`、`config.py` 加新增通道模块;② 引入"通道抽象"是新架构决策;③ 通道选择若支持运行时热切会新增配置重载机制。放弃: micro 两文档快速通道(会跳过架构与模块门禁,正是本次 P0 想避免的"端点语义分叉无人评审"局面)。
- [D-020-004] 2026-12-24 范围显式化: **本次只迁移文本对话(含 Agent 工具调用);图片/视频对话与向量嵌入不移植、不静默替换**。理由: A-1/E10 实测 :11435 图片输入 HTTP 500(`image input is not supported … mmproj`),A-1/E11 实测 :11435 无 `/v1/embeddings`、:8300 返回 501 `Start it with --embeddings`——两服务均无可用提供方,移植等于把可用代码换成必失败代码;R-008/R-010/R-017/R-018 与记忆知识库的**用户可见处置**留给 Q-2 由用户裁定。放弃: 顺手把图片路也改成兼容通道(制造假可用)、顺手伪造 embeddings 调用(无提供方,违反"不猜测不伪造")。
- [D-020-005] 2026-12-24 编号冲突处置: **`core/video.py` 朝向归一化遗留项改预指 R-021**。理由: `INDEX.md:42` 原把该项预指为 R-020,而 R-020 已按 `references/req-id.md` 自增规则(历史表最大 R-019 + 1)分配给本次兼容通道;预指非正式分配,冲突由此产生。处置随本次 INDEX 写盘同批落地,`analysis.md §矛盾归因` 的记录与实际 diff 对齐。放弃: 让本次需求占用"历史表已预指"的编号(会打乱 R-019/R-020 的既成事实与已提交文档)。
- [D-020-006] 2026-12-24 单测解释器(AC-2 硬门禁前置): **`/home/user/miniconda3/bin/python -m pytest`**。理由: 仓内无项目虚拟环境(A-1 未找到项:仓库外无 `pyvenv.cfg`),`/usr/bin/python3 -m pytest` 实测 `No module named pytest`,而后端 uvicorn(pid 1268)正跑在 `/home/user/miniconda3/bin/python`(3.10.14,含 pytest 9.0.3)上;AC-2 与 AC-7 的"全绿"必须绑定可回读的解释器,否则"跑不了"会被误记为"跑过了"。放弃: 新建 venv(为一条命令引入新的环境维护面)、用系统 python(无 pytest,只能得到假失败)。

- [D-020-007] 2026-12-24 记账水位纠正(风险 R-7 关闭): **`state.repo` 三值按 git 真相改写 —— `remote` → `https://github.com/ls306196689/SunChat.git`、`branch` → `master`、`last_pushed_commit` → `560bb25f4a9081e044b86f610d91f2dd9af579c2`**。理由: 原记 `remote:"origin"` / `branch:"main"` / `last_pushed_commit:"fa44e299"` 三项均与可回读的 git 状态矛盾(本地分支是 master 且无 upstream;唯一远端引用 `refs/remotes/origin/master` = `560bb25f`;`fa44e299` 经 `git merge-base --is-ancestor fa44e299 origin/master` 判定**非祖先**,即其提交说明里的"push 记账"并未真正推送)。该错误水位有实际危害: `compliance/engine.py` 的 `pending_base()` 链序是 adopted_at_commit → `@{u}` → `last_pushed_commit`,本仓无 upstream 使链落到第三项,于是敏感自检基线被抬到未推提交 `fa44e299`、只扫 `pending=1`,静默漏掉 `fa44e299` 自身的新增行(fail-open)。改后 `git rev-list 560bb25f..HEAD --count` = 2,两条待推提交(`1e6605a6` + `fa44e299`)全部进入扫描面。放弃: 设 upstream(会给 master 引入远端耦合,超出本次范围)、记 `adopted_at_commit`(语义是"迁入基线",本次不是迁仓)。

- [D-020-008] 2026-12-24 推送欠账与 tracking ref 对齐: **`05b41c0a` 挂 `push_pending=true`,本地 `refs/remotes/origin/master` 按 GitHub API 回读值对齐到 `4b08ff41`**。理由: 连续三次推送(`ls-remote`/`fetch`/`push`,末次显式 URL + `timeout 90`)均 exit 124 且零输出,同因即"到 `github.com:443` 的 TCP 连接在 8 s 内失败",而同一时刻 `api.github.com` 返回 200/~1.03 s —— 故障面是 git 传输端点而非整体网络,继续重试无信息增量,按"连续 3 次同因停手"停止。远端水位以 API 读值 `object.sha=4b08ff41` 为权威证据(不靠本地引用),故 `last_pushed_commit` 保持 `4b08ff41`、真实欠账 = 1 条(`05b41c0a`)。附带修正: 因 D-020-007 有意不设 upstream,推送用显式 URL 完成,**不会**推进 tracking ref,于是 `origin/master` 停在 `560bb25f`、`origin/master..HEAD --count` 虚报 4;`git update-ref refs/remotes/origin/master 4b08ff41` 后回落到 1,使后续会话的 `origin/<branch>` 回读与 API 真值一致。放弃: 第四次重试(同因、无新证据)、设 upstream(仍超范围)、把未成功的推送记为成功(违反硬规则 15)。

## 澄清阶段(clarify)

(待 Q-1~Q-5 逐条裁定后追加 D-020-009 起)
