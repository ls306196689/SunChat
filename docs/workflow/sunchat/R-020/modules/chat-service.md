# 模块: chat-service(会话消费 + 能力门禁)

状态: draft r1 | 修订轮次: r1 | 日期: 2026-12-27 | 触发: R-020/FR-11(兼 FR-5,7,12) | 上级: `R-020/design-change.md` r1(M5,C9,C11)

## 修订记录

| 版本 | 日期 | 变更 | 触发 |
|---|---|---|---|
| r1 | 2026-12-27 | 初稿 | Phase 5 第 5 个(M4 文档完成) |

## 对外接口

文件:`backend/services/chat_service.py`(619 行),全局单例 `chat_service`。**对外签名全部不变**。

| 接口 | 签名 | 变更 |
|---|---|---|
| 非流式主链路 | `process_message(user_id, session_id, content, memory_enabled=True, search_enabled=True, model=None, extract_memory_inline=False, images=None) -> Dict` | 内部改消费 M3 的**兼容视图**(541-543 两行不改);空内容守卫(544-545)保留;`tokens_used` 改取 `usage.completion_tokens`(拿不到时保留 `len//4` 粗估) |
| 流式主链路 | `stream_reply(ctx, content, model=None, images=None)` | 返回类型由 `Generator[str]` 变为 `StreamResult`(Iterator 子类,`chat_service` 的调用方只迭代文本 ⇒ 兼容);透传 `.meta` 供收尾落 evt |
| 消息组装 | `to_chat_messages(ctx, content, images=None) -> List[Dict]` | **能力门禁点**:带图/带帧时按通道能力判定(见内部关键逻辑 2) |
| 流式收尾 | `finalize_stream(user_id, session_id, content, full, ctx, memory_enabled=True)` | 增读 `StreamResult.meta` 落 `evt=llm.request`;落库与记忆提取行为不变 |
| 轻转发 | `generate(prompt, system, model)` / `generate_stream(...)` | 不变(转发 M3) |
| 上下文构建 | `build_context(...)`、`to_dict`、会话增删改 | 不变 |

## 能力说明

- **提供**:
  - 主聊天链路在**任一通道**上的消费(非流式 + 流式),事件帧形状不变(AC-3/R-019/R-016 回归)。
  - **图片/视频能力门禁**:请求带图而当前通道 `capabilities().vision=false` → 显式失败 + 可读提示 + `evt=llm.capability`(取代现状的"静默 strip")。
  - **嵌入能力门禁**:记忆/知识库检索触发嵌入而通道无提供方时,同样显式提示。
  - 真实 token 计数入日志与落库。
- **不提供**:
  - 不做图片上传/存盘/回显(既有 `chat-image` 模块保留)。
  - 不做抽帧(既有 `core/video.py` 保留)、不做姿态分析(既有 `core/pose.py`/`pose_report.py` 保留)。
  - 不拼通道请求体(交给 M3/M1)。
  - 不改前端(提示经既有 error 帧下发)。

## 内部关键逻辑

1. **消费兼容视图**:`process_message` 的 `raw.get("message",{}).get("content","")` 与 `raw.get("eval_count",0)` 两行**不改**(M3 的 `chat()` 返回兼容视图);`tokens_used` 优先取 `usage.completion_tokens`,缺省回落 `len(full)//4`。
2. **能力门禁(C9,取代 D-402 的静默 strip)**:`to_chat_messages` 现有末段"非 vision 模型 → 逐条 `pop('images')` + 一条 warning"改为三分支 ——
   - `LLM_IMAGE_GATE_STRICT=true`(默认)且 `capabilities().vision=false` 且请求带图/带帧 → 抛 `LLMCapabilityError`(缺项 `vision`,提示文案说明"当前通道 X 不支持图片/视频输入,需要带 Y 的实例")+ `evt=llm.capability`;
   - `LLM_IMAGE_GATE_STRICT=false` → **保留现状 strip 语义**(回滚开关,R-15 的撤销路径);
   - vision=true → 按通道形状组装消息(本次只有 ollama 通道真用到;compat 侧图片迁移留后续需求)。
   - 覆盖到的用户可见路:R-008 图片问答、R-010 视频抽帧(复用图片通道)、R-011 上传态、R-017/R-018 的 VLM 教练报告(`core/pose_report.py`)、R-014/R-019 移动端相册图。
3. **嵌入门禁(C11)**:记忆检索与知识库问答触发嵌入处(`core/embedding.py` 入口)在通道 `capabilities().embeddings=false` 且无可用嵌入服务时抛 `LLMCapabilityError` 可读提示 + evt;**嵌入路本身不移植**(仍打 `EMBEDDING_API_URL`),代码路径与调用逻辑不删不改。
4. **流式收尾落 evt**:`finalize_stream` 读 `StreamResult.meta`(`predicted_n`/`reasoning_chars`/`finish_reason`/`usage`/`elapsed_ms`)落 `evt=llm.request`;`evt=` 行永不聚合;`delta`/`meta` 帧零日志(R-013 约定)。
5. **错误可见形态**:M3/M1 抛出的 `LLMError` 沿 `stream_reply`/`process_message` 上抛到 `routes/chat.py:543` 的异常分支 → `user_message()` 进 `{"type":"error","error":…}` 帧(C10);本模块不吞异常、不改帧形状。
6. **轻调用不改**:`apply_memory_extraction`/`extract_memories_async` 等仍走 M3 `generate`(轻调用语义,D-020-022),失败快速回退不变。

## 依赖

| 模块 | 使用的接口名 | 其文档 |
|---|---|---|
| M3 llm-service | `chat()`、`chat_stream()`、`generate()`、`StreamResult.meta` | `R-020/modules/llm-service.md` |
| M4 agent-llm | `agent_llm.generate()`(工具路由) | `R-020/modules/agent-llm.md` |
| M1 llm-channel | `get_channel().capabilities()`、`LLMCapabilityError` | `R-020/modules/llm-channel.md` |
| M2 model-manager | `resolve_chat_model()`、`supports_vision()` | `R-020/modules/model-manager.md` |
| core/video · core/pose_report | 抽帧与 VLM 报告(带图请求来源) | `design/modules/chat-image.md`(附录)/ R-017 |
| core/embedding · services/knowledge_service | 嵌入触发点(门禁来源) | 基线(预流程)/ R-008 |
| app/config | `LLM_IMAGE_GATE_STRICT`、`CHAT_IMAGE_*` | `backend/app/config.py` |
| 路由消费方 | `app/api/v1/routes/chat.py`(`stream_chat`/`create_message`) | `R-020/design-change.md` C10 |
