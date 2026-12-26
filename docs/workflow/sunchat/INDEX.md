# sunchat 需求台账

当前需求 ID:R-020(LLM OpenAI 兼容通道,**requirements** —— 冻结门禁 `requirements_confirmed` 已过,用户原话"确认冻结,进架构阶段";取证校正见 A-2/D-020-016) | R-019 仍 active(execute 6/6 步已完成,归档节点待确认) | R-018 仍 active(execute,step-5 待真人素材) | 下一个将分配:R-021 |
设计基线:见 baseline.md

## 需求历史
| ID | 主题 | 类型 | 状态 | 基线修订 | 起止日期 |
|---|---|---|---|---|---|
| (预流程) | sunchat-opt 系统优化收敛(S1-S9) | feature | done | - | 2026-09-05~06 |
| (预流程) | memory-retrieval-opt 记忆检索优化 | iteration | done | 产出 design/ 基线 | 2026-09-06 |
- 预流程两条为 req-dev 引入前的旧工件,原位保留于
  `docs/workflow/sunchat-opt/`、`docs/workflow/memory-retrieval-opt/`(只读归档,追溯编号经
  用户确认豁免,2026-09-08)。
- 本台账自 R-001 起执行 R-NNN 主线;commit 必须含 R-NNN。

| R-001 | 天气直查(wttr.in 数据源+对话直查+Agent get_weather 工具) | feature | done | weather-core/chat-direct-weather | 2026-09-08 |
| R-002 | Agent 工具框架 user_id 注入缺陷修复 | bugfix | done | - | 2026-09-08 |
| R-003 | 直查短路补全(行情)+/health 探活缓存 | iteration | done | - | 2026-09-08 |
| R-004 | session_id 统一400校验+日志轮转与30天清理 | bugfix | done | - | 2026-09-09~10 |
| R-005 | session 契约收口(GET 400+分页限幅+Agent 非法 id 400+死文件清理) | bugfix | done | - | 2026-09-11 |
| R-006 | 热路径延迟优化(去重复 LLM/行情调用+轻调用短超时+/health 缓存) | iteration | done | - | 2026-09-11 |
| R-007 | 资源与数据层加固(DB 索引+记忆提取线程池+天气/行情 TTL 缓存) | iteration | done | - | 2026-09-11 |
| R-008 | 对话图片输入(多模态 V1:图片问答+存盘+历史回显) | iteration | done | chat-image(新增) | 2026-09-11 |
| R-009 | 语音输入 V2(faster-whisper 本地转写+输入框回填确认) | iteration | done | speech-in(新增) | 2026-09-11 |
| R-010 | 视频输入 V3(PyAV 抽帧复用图片通道) | iteration | done | chat-image 附录 | 2026-09-11 |
| R-011 | 图片交互 UI 优化(上传态机+乐观预览+重试+拖拽遮罩+灯箱) | iteration | done | chat-image 附录二 | 2026-09-11 |
| R-012 | 多模态响应字段路径修复(axios拦截器双解包致image_id恒undefined) | bugfix | done | - | 2026-09-11 |
| R-013 | 日志体系完善(请求关联trace+环节事件evt+高频降噪聚合) | iteration | done | observability(新增) | 2026-09-11~12 |
| R-014 | 局域网手机扫码接入(配对二维码+移动端会话页+相册图/视频/语音收发) | feature | done | mobile-pair(新增) | 2026-09-13 |
| R-015 | 手机扫码端缺陷修复(/m 裸渲染脱离桌面壳+dev 端口提示) | bugfix | done | mobile-pair 修订 | 2026-09-13 |
| R-016 | 手机上传失败诊断通道+multipart CT 隐患+缓存毒化治理 | bugfix | active | - | 2026-09-13 |
| R-017 | 跑步姿态分析(密帧+MediaPipe关键点+量化指标+VLM教练报告) | feature | active | - | 2026-09-13 |
| R-018 | 跑姿抽帧朝向归一化(以人体头脚轴为基准,修 R-017/R-11 横躺量错轴) | bugfix | active | - | 2026-09-26 |
| R-019 | 聊天界面响应式移动端适配(自动适应各种手机) | iteration | active | mobile-pair 增量(design-change,归档回写) | 2026-12-23~ |
| R-020 | LLM OpenAI 兼容通道(:11435 local-llm-manager,修主链路 P0) | iteration | active | - | 2026-12-24~ |

## 需求间依赖与遗留提示
- R-017 step-8(真人实拍对账)自 2026-09-26 起**前置依赖 R-018**:抽帧未做朝向归一化,
  手机素材人体在帧内横躺→v2 竖直法量错轴(取证 R-018/analysis.md;风险登记
  R-017/state.risks[R-11] occurred)。R-018 落地后再回到 R-017 step-8 完成实拍对账与归档。
- ⚠同族遗留(未立需求):`backend/core/video.py`(R-010 视频对话抽帧路)同样不做朝向
  归一化,竖拍视频喂 VL 模型时帧内人亦非正立。改动波及全部视频对话,建议单立需求
  (2026-12-23:原建议的 R-019 已被"聊天界面响应式移动端适配"占用;2026-12-24:R-020 已
  分配给"LLM OpenAI 兼容通道",本项预指改 **R-021**,见 R-020/decisions.md [D-020-005])。
- R-019(聊天界面响应式移动端适配)基于 R-014/R-015 mobile-pair 基线增量设计;
  与 R-016(mobileDiag canary)、R-017(/m 🏃分析按钮)共存,改动不得破坏诊断通道与姿态埋点。
- R-020(LLM OpenAI 兼容通道)基于 R-001(调用路与 SSE 契约)、R-006(超时与降级)、
  R-008(图片对话)、R-013(日志体系)做增量设计;只迁移文本对话(含 Agent 工具调用),
  图片/视频对话与向量嵌入不移植(两服务均无提供方,取证 R-020/analysis.md A-1/E10,E11)。
  不改前端(含 R-019 `/m`)、不改鉴权;改动面 `core/llm.py`、`core/model_manager.py`、
  `config.py` + 新增通道模块。
- R-020 取证校正(2026-12-26,`R-020/analysis.md` **A-2/E19~E27** + decisions **D-020-016**):
  冻结件原先引用的 `A-1/E19~E23` 从未入档,12-26 取回一手输出并复测后 —— ① 上游回显
  `service: :8300 (llama-server)` 与 ② 并发 429 `slot busy` 两项**降级为假设**(错误体逐字
  摘录不含 `service` 字段;三度并发 n=4/8/8 均 `n429=0`;全仓 + 全转录 grep 只命中 R-020 自身
  文档与压缩摘要);③ 可回读的硬事实换成 `core/llm.py` 四条出口无状态码分支(流式 124 行
  `[Error: …]` 进可见流、非流式 136 行静默空串),FR-12/AC-10 据此保留;④ 12-26 llama-server
  已带 `--mmproj`,**图片输入 200 可用** ⇒ FR-9/FR-11 能力判定不得硬编码、AC-9 运行时验证改在
  "能力判定为不支持"的配置下做,图片迁移留作后续需求候选(风险 R-10,R-020 范围不变)。
