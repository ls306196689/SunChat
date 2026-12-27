# R-020 增量设计:LLM OpenAI 兼容通道

需求: R-020 | 类型: iteration | 基线: `docs/workflow/sunchat/design/`(baseline.md 最新修订 2026-09-13 / R-015) | 状态: **architecture_confirmed(r1)** | 日期: 2026-12-26 起草 / 2026-12-27 门禁确认
输入: `R-020/requirements.md`(v1 冻结 + 2026-12-26 取证校正)、`R-020/analysis.md`(A-1/E1~E18、A-2/E19~E27)、`R-020/decisions.md`(D-020-001~D-020-017)
取证基线(代码现状,2026-12-26 读盘): `backend/core/llm.py`(216 行)、`backend/core/model_manager.py`(349 行)、`backend/core/agent/llm.py`(71 行)、`backend/services/chat_service.py`(619 行)、`backend/app/api/v1/routes/chat.py`(547 行)、`backend/app/config.py`

## 修订记录

| 版本 | 日期 | 变更 | 触发 |
|---|---|---|---|
| r1 | 2026-12-26 | 初稿:通道抽象 + OpenAI 兼容传输的增量设计(变更清单 C1~C14、模块表 M1~M6、数据流、6 条关键时序、通道接口契约、风险表 R-1~R-15、可观测性、测试约定、不做清单) | 冻结门禁 `requirements_confirmed` 过(D-020-017),进入 architecture |
| r1(门禁) | 2026-12-27 | **架构门禁确认,无内容变更**;`gate:architecture` 复跑 FAIL=0(6 PASS)后经 AskUserQuestion 单独提问,用户明示"确认架构,进模块设计";phase → modules | 用户原话,见 decisions.md **D-020-018** |

## 技术选型

| 项 | 选择 | 理由(一句话) |
|---|---|---|
| 通道抽象形态 | 新增包 `backend/core/channels/`(`__init__.py` 门面 + `base.py` 接口/错误类型 + `ollama.py` + `compat.py`),`core/llm.py` 退化为**保留原签名的门面** | 两通道只差传输与响应解析,共用一个 `requests.Session`;门面保签名 ⇒ AC-3 的"Ollama 请求体逐字段不变"可在原调用面上断言 |
| OpenAI 兼容客户端 | **自写 SSE 解析**,复用 `core/llm.py` 的 `_http` 全局会话(`iter_lines`) | 零新依赖(不引 `openai` SDK);既有 `chat_stream` 已是 `iter_lines` 同构解析,增量最小 |
| 通道开关 | `data/model_config.json` 的 `llm_channel` 键,**每请求现读**(不做 TTL 缓存) | AC-8 要求"保存后下一条消息即生效";TTL 缓存会引入"最多 N 秒不生效"的竞态语义,而一次 `open+json.load` 是 µs 级(风险 R-14 有实测兜底) |
| 端点配置 | 新增 `LLM_COMPAT_API_URL`(默认 `http://localhost:11435`);**`LLM_API_URL` 语义不变**,仍是 Ollama 通道端点 | 避免"改 URL 即切通道"的歧义(本次 P0 的根因之一就是 URL 与通道混在一起);AC-3 回归时 Ollama 侧 URL 与请求体都不动 |
| 模型名映射 | compat 通道发送的 `model` 字段 = 映射结果,且**必须 ∈ `/v1/models` 发布集**,否则我方显式失败 | A-2/E23 vs E26② 证明上游行为不稳定(12-24 未知名静默 200、12-26 显式 404),不能拿上游拒绝当校验 |
| `max_tokens` | 仅 compat 通道发送 `max(既有配置值, LLM_MAX_TOKENS_FLOOR=4096)`;Ollama 通道**继续不发送**(现状 payload 无此字段) | FR-7 只针对 compat(A-1/E9 低值→空回答);Ollama 侧加字段会破坏 AC-3 的逐字段回归 |
| reasoning 计数口径 | 以**字符数**为主(`reasoning_chars`,两通道同构可得)+ 记 `completion_tokens` 与 `timings.predicted_n` 两个 token 总量;不引分词器 | A-2/C9 证明 `predicted_n − completion_tokens` 恒 0、可见 token 数需分词才能得到;字符数零依赖且可断言,token 总量供量级判断 |
| 能力声明 | 通道各自声明 `capabilities()`;compat 侧默认 `vision=false, tools=true, embeddings=false`,可由 `model_config.json` 可选键覆盖 | `/v1/models` 无能力字段;`tools=true` 有实测依据(A-1/E14、A-2/E26④),`vision=false` 是保守缺省且**可配置回滚**(A-2/C12:12-26 mmproj 已加载,硬编码 false 会说假话) |
| 错误类型 | 新增 `LLMError` 基类 + `LLMUnavailableError`(连接失败/路径 404)/`LLMBusyError`(429)/`LLMEmptyContentError`(200 但可见 content 空)/`LLMCapabilityError`(能力门禁),各带 `channel`/`base_url`/`status`/摘要 | 四条出口现在只有 `raise_for_status()`(A-2/E22),`str(e)` 直接进用户气泡(`routes/chat.py:543`);类型化才能给出"通道 + 我方端点 + 原因" |
| 单测解释器 | `/home/user/miniconda3/bin/python -m pytest` | D-020-006(仓内无 venv,系统 python 无 pytest) |
| 新依赖 | **无** | FTS5/RRF 时代的既有取向延续;SSE 与 HTTP 全部标准库 + 既有 `requests` |

## 变更清单(相对基线)

> 基线在册模块:weather-core / chat-direct-weather / chat-injection / chat-image / speech-in / fts-index / hybrid-search / storage-consistency / eval / observability / mobile-pair。
> `core/llm.py` 与 `core/model_manager.py` 属**预流程基础设施**,基线未给它们独立模块文档(仅在 `chat-direct-weather.md` 的依赖表里以"基线(预流程 S8)"指认),故本次为它们**新建**模块文档,不算"替换基线"。

| # | 动作 | 对象(模块/接口) | 内容 | 触发 FR | 关联历史 | 兼容性 |
|---|---|---|---|---|---|---|
| C1 | 新增 | `core/channels/base.py`:`LLMChannel`(接口)、`ChannelResult`、`ChannelCaps`、`LLMError` 家族、`resolve_channel()` | 通道契约与错误类型;`resolve_channel()` 每请求现读 `model_config.json` 的 `llm_channel`,非法/缺失回退 `LLM_CHANNEL_DEFAULT` 并落 evt | FR-1/2/8/10/12 | 基于 R-001 的 `core/llm.py` 调用路 | 纯新增,无既有调用方 |
| C2 | 新增 | `core/channels/ollama.py`:`OllamaChannel` | 把现有 `/api/chat` 请求体与 NDJSON-SSE 解析**原样搬入**(`model/messages/temperature/stream`,逐字段不动);`list_models`→`/api/tags`、`is_available`→`/api/tags` 200、`supports_vision`→`/api/show` capabilities | FR-2/3/9 | 修改 R-001(E1)、R-006(E2 探活 TTL)、R-008(`supports_vision`) | 兼容(行为搬移,AC-3 快照断言) |
| C3 | 新增 | `core/channels/compat.py`:`OpenAICompatChannel` | `POST {base}/v1/chat/completions`;流式逐帧 `choices[0].delta.content` + `data: [DONE]` 收尾;`reasoning_content` 丢弃只计字符;`tool_calls[].function.arguments` 原样回传;`max_tokens` 下限;非 2xx → `LLMError` 家族 | FR-1/5/6/7/12 | 基于 R-001 事件契约(新增第二条传输) | 纯新增 |
| C4 | 新增 | `core/channels/__init__.py`:`get_channel()`、`active_channel_name()`、全局 `channel` 门面导出 | 通道选择 + 实例缓存(按通道名单例,无请求级状态) | FR-2/10 | - | 纯新增 |
| C5 | 修改 | `core/llm.py`:`OllamaService.chat/generate/generate_detailed/chat_stream/embed/check_availability` | **签名与返回形状全部不变**,内部改为委派当前通道;`chat`/`generate_detailed` 返回 `ChannelResult` 的 dict 兼容视图(保留 `message.content` 与 `eval_count`/`prompt_eval_count` 键,值取自 `usage`);四条出口的非 2xx 统一抛 `LLMError`;流式 `generate(raise_on_error=False)` 不再 `yield [Error: …]` 而先落 evt failure 再按既有语义返回 | FR-2/8/12 | 修改 R-001(调用路)、R-006(轻调用短超时保留)、R-013(evt) | **兼容**(AC-3:Ollama 请求体快照逐字段不变;调用方 `chat_service` 4 处 + 轻调用 4 处不改签名) |
| C6 | 修改 | `core/model_manager.py`:`get_available_models/is_available/supports_vision/resolve_chat_model/get_chat_models/get_embedding_models/_model_exists/get_status` | 清单/探活/vision 改走**当前通道**(不再硬编码 `/api/tags`、`/api/show`);`resolve_chat_model` 增"名称映射"层(映射结果必须 ∈ 发布集,否则显式失败);`get_status` 增 `channel` 字段 | FR-3/4/9 | 修改 R-001(清单)、R-006(探活 TTL 与边沿触发降噪保留)、R-008(vision 缓存) | **兼容**(TTL 缓存语义、`invalidate_availability_cache()`、边沿 evt 均保留;`/models` 路由响应只增不改) |
| C7 | 修改 | `core/model_manager.py`:`_load_config/_save_config` | `_load_config` 额外保存**整个原始 dict**(`_raw_config`);`_save_config` 在原始 dict 副本上更新三键后写回 —— 否则 `set_chat_model()` 会把 `llm_channel` 键**抹掉**(现状 `_save_config` 只写 `chat_model/embedding_model/vector_store_model` 三键) | FR-10 | 基于 R-005/R-008 的运行时持久化 | 兼容(三键语义不变;新增"保留未知键") |
| C8 | 修改 | `core/agent/llm.py`:`AgentLLM.generate/supports_tools/_resolve_model` | 请求改走当前通道(`tools` 透传);响应解析 `choices[0].message`(compat)与 `message`(ollama)由通道归一;`supports_tools()` 从"模型名启发式"改为"通道 `capabilities().tools` 优先、名称启发式兜底" | FR-6 | 修改 R-001(Agent 工具框架)、R-002(user_id 注入不变) | **兼容**(现状启发式在 `local` 这类发布名下必判 False ⇒ 工具循环被误关,本条同时修掉该缺陷) |
| C9 | 修改 | `services/chat_service.py`:`process_message/stream_reply/to_chat_messages/finalize_stream` | `process_message` 消费 `ChannelResult`(content/`usage.completion_tokens`/`finish_reason`),空内容守卫保留;`finalize_stream` 的 `tokens_used=len//4` 粗估改取真实 usage(拿不到时保留粗估);`to_chat_messages` 的"非 vision 静默 strip"分支改为**能力门禁**:带图/带帧且 `capabilities().vision=false` → 抛 `LLMCapabilityError`(可读提示)+ evt;Ollama 通道保持 strip 语义(回滚开关见 C13) | FR-11 | 修改 R-008(图片注入 D-402 strip)、R-010(视频抽帧复用图片通道)、R-013(evt) | **部分破坏(有意)**:strip 静默降级 → 显式失败 + 提示,正是 Q-2/D-020-010 的裁定;回滚开关 `LLM_IMAGE_GATE_STRICT=false` 恢复 strip |
| C10 | 修改 | `app/api/v1/routes/chat.py`:`stream_chat` 的 `gen()` 异常分支(L543) | `yield _sse({"type":"error","error":str(e),…})` 改为 `e.user_message()`(含通道名 + **我方发起的 base URL** + 状态码/原因);**事件帧形状与键名不变**(`type/meta/delta/done/error`) | FR-4/8/12 | 修改 R-001(SSE 契约)、R-013(`evt=chat.stream` done/fail)、R-016(canary 不受影响) | 兼容(帧形状不变;只有 error 帧的文案内容变好) |
| C11 | 修改 | `core/embedding.py` 入口 + `services/knowledge_service.py` 调用面 | 嵌入路**本次不移植**(仍打 `EMBEDDING_API_URL`),只在入口加能力判定:通道无嵌入提供方时抛 `LLMCapabilityError` 可读提示 + evt;代码路径与调用逻辑不删不改 | FR-11 | 基于 R-008/R-017/R-018 与记忆知识库现状(A-1/E11 双服务 501/404) | 兼容(新增判定;既有可用时行为不变) |
| C12 | 修改 | `utils/logger.py` 域清单(横切 observability) | 新增域 `llm`,动作 `channel`(通道生效)/`request`(每次 LLM 请求)/`failure`(五类降级)/`capability`(门禁拦截)/`catalog`(清单探测);沿用 `log_event` 与字段净化,`evt=` 行永不聚合 | FR-6/8/10/11/12 + AC-6 | 修改 R-013(observability 域清单与规范) | 兼容(只增域与动作) |
| C13 | 修改 | `app/config.py` | 新增 `LLM_COMPAT_API_URL`(默认 `http://localhost:11435`)、`LLM_CHANNEL_DEFAULT`(默认 `openai_compatible`)、`LLM_MAX_TOKENS_FLOOR`(默认 4096)、`LLM_IMAGE_GATE_STRICT`(默认 true)、可选 `LLM_COMPAT_API_KEY`(默认空,日志只记"是否存在")。**不设通道配置 TTL 键** —— 通道选择每请求现读(见技术选型) | FR-7/10/11 | 基于 `config.py:18-21` 既有 LLM 键 | 兼容(只增键;`LLM_API_URL` 语义不变) |
| C14 | 新增 | `tests/test_llm_channels*.py`(单测) | 通道层单测: SSE 逐帧/`[DONE]`、reasoning 不并入正文、`tool_calls` 解析、名称映射命中/未命中、`max_tokens` 下限三档、404/5xx/不可达/429 错误路径、`_save_config` 保留 `llm_channel`、能力门禁、Ollama 请求体快照 | FR-1~12 / AC-2/3/4/5/9/10 | 单测硬门禁(硬规则 11) | 纯新增 |

## 模块划分表

| # | 模块 | 职责边界 | 依赖 | 文档路径 |
|---|---|---|---|---|
| M1 | **llm-channel**(新增) | 通道契约(`LLMChannel`/`ChannelResult`/`ChannelCaps`)、两传输实现(Ollama / OpenAI 兼容)、通道选择与端点解析、错误类型家族、`max_tokens` 下限、能力声明。**只做传输与解析,不认识会话/消息落库/Agent 编排** | `app/config`(端点与开关)、`utils/logger`(evt)、`data/model_config.json`(只读 `llm_channel`) | `R-020/modules/llm-channel.md` |
| M2 | **model-manager**(修改) | 模型清单/探活/vision 能力**按当前通道**探测;运行时模型名解析与**映射层**(映射结果必须 ∈ 发布集);`model_config.json` 持久化(**保留未知键**);`get_status` 暴露通道 | M1(通道接口)、`app/config` | `R-020/modules/model-manager.md` |
| M3 | **llm-service**(修改) | `core/llm.py` 门面:`chat/generate/generate_detailed/chat_stream/embed/check_availability` **签名不变**,内部委派 M1;非 2xx 归一成 `LLMError`;保留 `raise_on_error` 既有语义;`_http` 全局会话归属地 | M1、M2(模型名解析) | `R-020/modules/llm-service.md` |
| M4 | **agent-llm**(修改) | `core/agent/llm.py`:Agent 路的工具调用传输(`tools` 透传、`tool_calls` 解析归一)、`supports_tools()` 取通道能力 | M1、M2 | `R-020/modules/agent-llm.md` |
| M5 | **chat-service**(修改) | `services/chat_service.py`:消费 `ChannelResult`(content/usage/finish_reason)、流式收尾 tokens、**图片/视频能力门禁**(strip → 显式失败)、嵌入路门禁入口 | M3、M4、`core/model_manager`(能力) | `R-020/modules/chat-service.md` |
| M6 | **observability-llm**(横切增量) | `evt` 新域 `llm.*` 五类动作的接线点与字段约定;错误文案的用户可见形态(`routes/chat.py` error 帧走 `LLMError.user_message()`) | `utils/logger`(基线 observability) | `R-020/modules/observability-llm.md` |

> 路由层 `app/api/v1/routes/chat.py` 不单列模块:它的改动只有 error 帧文案一处(C10),归属 M6 的"用户可见形态"约定 + M3 的 `user_message()`,避免为 5 行改动立一个模块。
> `app/config.py` 的 5 个新键(C13)归属 M1 的文档(端点与开关是通道契约的一部分),不单列模块。

## 依赖与数据流

```mermaid
flowchart TD
  CFG[app/config.py<br/>LLM_COMPAT_API_URL / LLM_CHANNEL_DEFAULT /<br/>LLM_MAX_TOKENS_FLOOR / LLM_IMAGE_GATE_STRICT]
  MCJ[(data/model_config.json<br/>llm_channel / chat_model / …)]

  subgraph M1[M1 llm-channel]
    SEL[resolve_channel<br/>每请求现读]
    BASE[LLMChannel 接口<br/>ChannelResult / ChannelCaps / LLMError 家族]
    OLL[OllamaChannel<br/>/api/chat · /api/tags · /api/show]
    CMP[OpenAICompatChannel<br/>/v1/chat/completions · /v1/models]
  end

  subgraph M2[M2 model-manager]
    CAT[list_models / is_available / supports_vision<br/>按通道探测]
    MAP[resolve_chat_model + 名称映射层<br/>结果必须 ∈ 发布集]
    PERSIST[_load/_save_config<br/>保留未知键]
  end

  subgraph M3[M3 llm-service]
    FACADE[core/llm.py 门面<br/>chat/generate/generate_detailed/chat_stream/embed]
  end

  M4[M4 agent-llm<br/>tools 透传 + tool_calls 归一]
  M5[M5 chat-service<br/>process_message / stream_reply / 能力门禁]
  RT[app/api/v1/routes/chat.py<br/>SSE meta·delta·done·error 帧形状不变]
  OB[M6 observability-llm<br/>evt=llm.channel/request/failure/capability/catalog]

  CFG --> SEL
  MCJ --> SEL
  MCJ --> PERSIST
  SEL --> BASE
  BASE --> OLL
  BASE --> CMP
  OLL --> CAT
  CMP --> CAT
  CAT --> MAP
  MAP --> FACADE
  MAP --> M4
  FACADE --> M5
  M4 --> M5
  M5 --> RT
  M1 -.-> OB
  M2 -.-> OB
  M3 -.-> OB
  M4 -.-> OB
  M5 -.-> OB
```

**无环论证**:依赖方向只有 `config/model_config.json → M1 → M2 → M3/M4 → M5 → routes`,M6 是横切(只被调用 `log_event`,不反向依赖任何业务模块)。两处潜在环的处置:
- M2 需要 M1 的通道接口做清单/探活,而 M1 的 `resolve_channel()` 只读 `model_config.json` 与 `config.py`(**不**调 M2)⇒ 不构成 M1↔M2 环。模型名映射放在 M2(它本来就拥有 `resolve_chat_model`),M1 只接收"已解析的模型名"参数。
- M3 门面调 M2 解析模型名(A-2/E22 现状即如此:`core/llm.py` 已 `from core.model_manager import model_manager`),M2 不回调 M3 ⇒ 单向。

## 关键时序

1. **流式主链路(默认 compat 通道)** — `POST /api/v1/chat/stream`
   `routes/chat.py:stream_chat` → `chat_service.stream_reply(ctx, content, model, images)` → `to_chat_messages()`(**能力门禁点**:带图且 `capabilities().vision=false` → `LLMCapabilityError`,否则按通道形状组装消息)→ M3 `core/llm.py:chat_stream()` → M1 `resolve_channel()`(现读 `llm_channel`,首次生效落 `evt=llm.channel`)→ `OpenAICompatChannel.stream()`:POST `/v1/chat/completions`(`model`=映射结果、`max_tokens`=下限抬高值、`stream=true`)→ 逐帧 `choices[0].delta.content` yield(`delta.reasoning_content` 只累计字符、**不并入**)→ 末帧读 `timings.predicted_n`、`data: [DONE]` 收尾 → 路由 `_sse({"type":"delta"})` 逐帧下发 → 结束 `finalize_stream()`(tokens 取 usage,拿不到则保留 `len//4` 粗估)+ `evt=llm.request`。
2. **非流式 `process_message`** — `chat_service.py:541` → M3 `chat()` → 通道返回 `ChannelResult{content, usage, finish_reason, model, timings}` → 门面转成**兼容视图** `{"message":{"role","content"}, "eval_count": usage.completion_tokens, "prompt_eval_count": usage.prompt_tokens, …}` ⇒ `chat_service` 现有 `raw.get("message",{}).get("content","")` 与 `raw.get("eval_count",0)` **两行都不用改**;空内容守卫(`chat_service.py:544-545` 的 `RuntimeError`)保留,由 M3 先落 `evt=llm.failure kind=empty_content`。
3. **Agent 工具循环** — `core/agent/agent.py` → M4 `agent_llm.generate(messages, tools)` → M1 通道透传 `tools`/`tool_choice` → compat 响应 `choices[0].message.tool_calls[].function.{name,arguments(JSON 字符串)}` 归一为 M4 既有 `{"message":{"role","content"[,"tool_calls"]},"model"}` 形状 → 编排执行工具 → 二轮;`supports_tools()` 取 `capabilities().tools`(compat=true)⇒ 修掉"`local` 名命中不了 known 列表 → 工具循环被误关"的现状缺陷(A-2/E26④ 实测 `tool_choice:"required"` 正常返回 `tool_calls`)。
4. **通道热切(AC-8)** — 用户改 `data/model_config.json` 的 `llm_channel` 并保存 → **下一条消息**的 `resolve_channel()` 现读到新值 → `evt=llm.channel`(生效值 + 来源 `model_config` + 端点 + 是否发生回退)→ 走新通道;取值非法/键缺失 → 回退 `LLM_CHANNEL_DEFAULT` 并落同一条 evt(带 `fallback=true`)。**不重启进程**;`set_chat_model()` 等写回操作因 C7 保留未知键而不会抹掉 `llm_channel`。
5. **能力门禁与四类降级** — 图片/视频/嵌入请求命中 `capabilities()` 缺项 → `LLMCapabilityError` → 路由 error 帧下发可读说明("当前通道 X 不支持 Y,需要带 Z 的实例")+ `evt=llm.capability`;上游非 2xx → M1 按状态码归类:连接失败/404 路径 → `LLMUnavailableError`、429 → `LLMBusyError`(可读"模型正忙、可稍后重试",**不自动排队、不进重试风暴**)、其他 5xx → `LLMError`;200 但可见 content 空 → `LLMEmptyContentError`。四类(加 empty 共五类)各落 `evt=llm.failure`(通道、**我方 base_url**、状态码、错误摘要、耗时、是否重试)。
6. **清单探测与 `/models` 路由** — `routes/models.py` / `/health` → M2 `get_status()`(增 `channel` 字段)/ `get_available_models()` → M1 通道 `list_models()`(compat → `/v1/models` 的 `data[].id`;ollama → `/api/tags` 的 `models[].name`)→ `evt=llm.catalog`(结果数与耗时,失败记返回码与体摘要);**compat 通道下不再出现 `/api/tags`、`/api/show` 请求**(AC-5,单测在 http 层打点断言路径)。

## 通道接口契约(Phase 5 模块文档的接口首节草案)

```python
# core/channels/base.py
@dataclass(frozen=True)
class ChannelCaps:
    vision: bool          # 图片/视频输入
    tools: bool           # function calling
    embeddings: bool      # 向量嵌入

@dataclass
class ChannelResult:
    content: str                      # 可见正文(reasoning 已剔除)
    finish_reason: str | None         # stop | length | tool_calls | …
    model: str                        # 实际回显的 model 字段
    usage: dict | None                # {"prompt_tokens":int,"completion_tokens":int}|None(流式常缺省)
    predicted_n: int | None           # timings.predicted_n(流式唯一 token 观测量)
    reasoning_chars: int              # 累计 reasoning 字符数(丢弃正文,只计数)
    elapsed_ms: float
    raw_keys: list[str]               # 诊断用:响应顶层键

class LLMChannel:                      # 两实现共同接口
    name: str                          # "ollama" | "openai_compatible"
    base_url: str                      # 我方配置值(错误文案与 evt 一律取此值,不取上游回显)
    def capabilities(self) -> ChannelCaps: ...
    def list_models(self) -> list[str]: ...
    def is_available(self) -> bool: ...
    def chat(self, messages, *, model, temperature, timeout=None,
             tools=None, tool_choice=None, max_tokens=None, stream=False
    ) -> ChannelResult | Iterator[str]: ...   # stream=True 时返回逐块可见文本的生成器

class LLMError(Exception):             # 基类:channel / base_url / model / status / summary / elapsed_ms
    def user_message(self) -> str: ...  # 用户可见文案(含通道名 + 我方端点 + 原因)
class LLMUnavailableError(LLMError): ...   # 连接失败 / 路径 404 / 模型未加载
class LLMBusyError(LLMError): ...          # HTTP 429
class LLMEmptyContentError(LLMError): ...  # 200 但可见 content 为空
class LLMCapabilityError(LLMError): ...    # 能力门禁命中(缺 vision/tools/embeddings)
```

**契约约束(Phase 5 必须逐条固化 + 单测)**
- `base_url` 与 `name` 是**我方配置值**;错误文案、evt 字段、单测断言一律取它,不得取上游响应体/响应头(`Server: local-llm-gateway/1.0`、传闻中的 `service:` 标注都不采信)—— AC-4 与日志设计第 1 条的机械落点。
- `chat(stream=True)` 的生成器只 yield **可见文本**(reasoning 不进 yield),`ChannelResult` 只在非流式返回;流式的 `predicted_n`/`reasoning_chars` 通过回调或末态对象暴露给 M3 落 evt(具体机制 Phase 5 定,单测断言计数值)。
- `max_tokens` 只由 compat 通道发送(ollama 通道忽略该参数)—— AC-3 的请求体快照据此断言。
- 名称映射在 **M2** 完成,M1 收到的 `model` 已是发布集内的 id;M1 只做"发布集校验"的兜底(不在集内 → `LLMUnavailableError`)。

## 风险评估

> 呈现视图,与 `state.risks` 同步(M2 写盘时序:先改本文档,再写 state)。R-1~R-10 在 state 里只记了 `level`,本表的概率/影响是架构阶段的读数;R-11~R-15 本次新增,写入 state 时带 `prob`/`impact`。

| id | 描述 | 概率 | 影响 | 缓解措施 | 状态 |
|---|---|---|---|---|---|
| R-1 | reasoning token 计入 `completion_tokens`,小 `max_tokens` 让可见 content 返回空串(A-1/E9 实测 8 token 全被吃掉) | 高 | 中 | FR-7 下限 4096 可配置 + `LLMEmptyContentError` 显式失败(不再静默空回答)+ AC-2 三档边界单测 | open |
| R-2 | compat 无 `/api/tags`、`/api/show`,只改 URL 会打断清单/探活/vision(A-1/E6,E7,E8) | 高 | 高 | C2/C6:清单与探活走通道实现;AC-5 在 http 层打点断言"compat 下不再出现 `/api/tags`、`/api/show`" | open |
| R-3 | 运行时 `org/name:tag` 与 compat 发布 id(`local`)不通(A-1/E5,E12;A-2/C13 另证当前加载的是 qwen4-35b 而配置写的是 flash-next) | 高 | 中 | C6 映射层 + "结果必须 ∈ 发布集"我方显式失败(不依赖上游拒绝)+ 命中/未命中单测 | open |
| R-4 | 图片对话与嵌入在两服务上无提供方,范围处理不当会扩大用户可见降级(A-1/E10,E11) | 中 | 中 | C9/C11 门禁给可读提示;Q-2 裁定不静默替换;`LLM_IMAGE_GATE_STRICT=false` 可回滚到 strip | open |
| R-5 | 双通道并存造成行为分叉与测试矩阵翻倍(A-1/C7) | 中 | 中 | 统一 `ChannelResult`/事件契约,通道只做传输;AC-3 请求体快照 + 两通道共用一套门禁单测 | open |
| R-6 | :11435 由 local-llm-manager 管理,换模型/重启期端点抖动会中断长请求(A-1/C8) | 低 | 中 | 显式失败 + 可重试(不静默重连);`evt=llm.failure` 可定位;探活 TTL 30s 沿用 | open |
| R-7 | 记账水位曾记错(`fa44e299`/`main`)使 pre-push 基线 fail-open 漏扫新增行 | 中 | 中 | 已按 git 真相改写(D-020-007),现基线取 `last_pushed_commit` 且每次 push 有回执 | **closed** |
| R-8 | github.com:443 git 传输通道时好时坏,记账提交推不上去 | 低 | 低 | 已消(R-8 关闭):显式 URL 推送 + API 回读为权威;ls-remote 挂起时改用 `api.github.com` git/ref | **closed** |
| R-9 | 上游非 2xx(429 繁忙/5xx/超时/模型未加载)在 SunChat 侧无状态码分支:流式 124 行把裸异常串 `[Error: … for url: …]` yield 进可见回答,非流式 136 行静默返回 `""`,路由 543 行 `str(e)` 直接进气泡(A-2/E22,E27) | 高 | 高 | FR-12 + C3/C5/C10:`LLMError` 家族按状态码归类 + `user_message()` 可读文案 + 不自动排队/不进重试风暴;AC-10 单测注入 429/5xx/超时三档(429 本机三度并发未复现,故以注入为主验证) | open |
| R-10 | 环境漂移使 12-24 取证与当前运行时不一致(mmproj 已加载 → 图片 200 可用;未知模型名两日行为不同;429 与 `service:` 两项归因降级为假设) | 中 | 中 | A-2 入档 + D-020-016 校正;能力与映射判定不硬编码、由配置可覆盖;运行时验证以单测注入为主 | open |
| R-11 | **`_save_config()` 只写三键**(`chat_model`/`embedding_model`/`vector_store_model`),任何一次 `set_chat_model()`/`set_embedding_model()` 都会把 `llm_channel` 从 `model_config.json` **抹掉** ⇒ 热切静默失效且无报错(现状代码读自 `model_manager.py:77-90`) | 高 | 中 | C7:`_load_config` 保存原始 dict、`_save_config` 在副本上更新三键后写回(保留未知键);单测:写含 `llm_channel` 的配置 → 调 `set_chat_model` → 回读断言键仍在 | open |
| R-12 | `AgentLLM.supports_tools()` 是**模型名启发式**(`core/agent/llm.py:57-67` 的 known 列表),compat 侧发布名 `local`(或映射名)命中不了 ⇒ 返回 False → 工具循环被误关,Agent 路静默退化成纯文本 | 高 | 中 | C8:改为"通道 `capabilities().tools` 优先、名称启发式兜底";单测断言 compat 通道下 `supports_tools()=True` 且工具循环真触发 | open |
| R-13 | SSE 事件帧形状回归:R-001 契约 + R-019 刚交付的 `/m` 界面 + R-016 canary 都吃这套帧;改传输时最容易动到 `type/meta/delta/done/error` 键 | 中 | 高 | C10 只改 error 帧的**文案内容**不改键名;帧形状快照单测(两通道各一组)+ AC-3/AC-7 全量 pytest + canary 走查 | open |
| R-14 | 每请求现读 `model_config.json`:性能(µs 级,可忽略)与**竞态**(用户保存瞬间读到半截 JSON → 解析失败) | 中 | 低 | 解析失败/缺键/非法值 → 回退 `LLM_CHANNEL_DEFAULT` + `evt=llm.channel fallback=true`(不静默改用别的值);单测覆盖"文件不存在/半截 JSON/非法取值"三档 | open |
| R-15 | compat 侧能力缺省 `vision=false` 在 **mmproj 已加载**的实例上会说假话:用户发图被门禁拦下,而其实可用(A-2/C12 实测 12-26 图片输入 200) | 中 | 中 | 能力可由 `model_config.json` 可选键覆盖;`LLM_IMAGE_GATE_STRICT=false` 回滚到 strip;提示文案说明"缺哪项能力、需要怎样的实例"以便用户自行开能力;图片路迁移留作后续需求候选 | open |

**四类检查**(M9 协议,每类至少显式标注):
- **技术**:R-1(空回答)、R-9(无状态码分支)、R-11(配置写回抹键)、R-12(名称启发式)、R-13(帧形状回归)、R-14(现读竞态)、R-15(能力缺省说假话)。
- **依赖**:R-2(无 `/api/tags`、`/api/show`)、R-6(端点由外部管理器掌握)、R-10(环境漂移);**零新依赖**(不引 openai SDK,`requests` + 标准库),故依赖类整体偏低。
- **性能**:R-14(每请求一次文件读,µs 级)、reasoning 拉长可见首帧(A-1/E15 实测 ~90 tok/s 而 `predicted_n` 远大于可见 token ⇒ 超时预算按 R-006 的 `LLM_TIMEOUT=300` 沿用、轻调用 `LLM_LIGHT_TIMEOUT=20` 需复核)、SSE 逐帧解析与既有 `iter_lines` 同构(无新增热点)。
- **安全**:无新增暴露面 —— 端点仍是 LAN 本地(`:11435`/`:11434`),鉴权不改;新增面只有"日志会不会记下敏感值":密钥只记**是否存在**、不记值;日志不记消息正文与图片数据(日志设计第 6 条);R-016 时代的"LAN 无鉴权"是既有 P1 评估项,**本次不扩大也不修**。

## 可观测性约定

- **错误信息 MUST 含**:出错位置(模块.方法)、通道名 `name`、**我方配置的 `base_url`**、模型名(请求值与回显值)、状态码或异常类型、耗时 ms、`finish_reason`(有则记)。禁止只写 `str(e)`。
- **用户可见形态**:`LLMError.user_message()` 一句话 = 通道 + 端点 + 原因(429 → "模型正忙,可稍后重试";能力门禁 → "当前通道 X 不支持 Y,需要带 Z 的实例");经 `routes/chat.py` 的 `{"type":"error","error":…}` 帧下发,**键名与帧形状不变**(R-013/R-016/R-019 零改动)。
- **evt 接线**(沿用 `log_event`,域 `llm`,五动作):
  | 动作 | 时机 | 必含字段 |
  |---|---|---|
  | `evt=llm.channel` | 进程启动 + 每次现读发现生效值变化/回退 | `channel` `base_url` `model` `source(model_config|env|default)` `fallback` |
  | `evt=llm.request` | 每次 LLM 请求结束(成功) | `trace_id` `channel` `model_req` `model_echo` `stream` `max_tokens_sent` `ttfb_ms` `ms` `finish_reason` `usage_prompt` `usage_completion` `predicted_n` `reasoning_chars` |
  | `evt=llm.failure` | 五类降级/失败 | `kind(unreachable|not_found|model_unavailable|busy|empty_content|capability)` `channel` `base_url` `status` `summary` `ms` `retried` |
  | `evt=llm.capability` | 门禁拦截 | `req_type(chat_image|video|embedding)` `channel` `missing(vision|tools|embeddings)` `hint_key` |
  | `evt=llm.catalog` | 清单探测 | `channel` `path` `count` `ms`,失败加 `status` `body_summary` |
- **降噪**:探活沿用 `is_available` 边沿翻转才 info(R-006/R-013);`delta`/`meta` 帧零日志;`evt=` 行永不聚合;`llm.channel` 只在**值变化**时记一条(否则每请求一行会淹掉日志)。
- **敏感约束**:不记消息正文、不记图片数据、不记密钥值(只记 `api_key=yes|no`)。

## 测试约定

- **框架与命令**:`cd /home/user/Documents/SunChat/backend && /home/user/miniconda3/bin/python -m pytest tests -q`(D-020-006;仓内无 venv,系统 python 无 pytest)。
- **覆盖基线**:M1~M6 的**对外接口全集** + AC-1~AC-10 逐条映射(映射表在 plan.md 落格)。
- **mock 策略**:在 **http 层打点** —— monkeypatch `core.llm._http.post`(及 `requests.Session.post`),返回构造的响应对象/字节流(SSE 逐帧文本、`[DONE]`、429/500/404 错误体),据此断言①请求体(路径、`model`、`max_tokens`、`tools`)②解析结果③错误类型与 `user_message()`。**不依赖真实 :11435**;实机走查属 AC-1/4/8/9 的运行时验证,在 plan 中单列步骤。
- **快照断言**:Ollama 通道请求体用 `json.dumps(payload, sort_keys=True, ensure_ascii=False)` 与改造前快照逐字段比对(AC-3);SSE 帧形状用键名集合断言(`type` ∈ {meta,delta,done,error},AC-3 + R-019 界面/R-016 canary 回归)。
- **豁免声明**:AC-1(真实 :11435 流式)、AC-8(运行中改配置不重启)、AC-9(运行时发图)、AC-7 的 canary 走查属**运行时验证**,单测无法覆盖 ⇒ 在 plan.md 声明理由并各配一条实机步骤。

## 不做清单

- 不改**前端**任何界面与 store(含 R-019 `/m`);提示复用后端既有 error 帧。
- 不引入 `openai` SDK / 任何新第三方依赖。
- 不移植**图片/视频对话**与**向量嵌入**到 compat 通道(只加门禁与提示;`core/embedding.py` 仍打 `EMBEDDING_API_URL`)。
- 不做多模型并发/负载均衡/多供应商路由(通道只有两个枚举值)。
- 不做后端**自动排队**或静默重试(429 只给可读语义 + 允许用户重试)。
- 不动 `local-llm-manager` 与 Ollama 的**进程与配置**(含 `--parallel`/slot 参数、mmproj 加载)。
- 不改**数据库结构**、不改**鉴权**、不做微信 webview 适配。
- 不给通道配置引入 **TTL 缓存**(现读;若 R-14 实测出问题,加 mtime 短路而不是 TTL 语义)。
- 不给 `reasoning_content` 做**前端折叠展示**(只丢弃 + 计数)。
- 不改 `AgentConfig.max_tokens=4000` 的默认值(只在 compat 发送时抬到下限 4096)。
- 不修 R-016 时代的"LAN 无鉴权"既有 P1 项(本次不扩大)。

## 自查(OPT-039 + design-phase 五问)

1. **每个模块职责一句话说清?** M1 传输与解析 / M2 模型名与清单 / M3 门面与错误归一 / M4 Agent 工具传输 / M5 会话消费与门禁 / M6 日志与用户可见文案 —— 各自一句可说清。
2. **去掉任一模块是否破坏功能?** M6 去掉则"当时打的哪个端点"又要靠现场探测(正是本次 P0 的定位成本)⇒ 保留;M4 去掉则 Agent 路要自己拼 compat 请求体(分叉回 R-001 时代)⇒ 保留。无多余模块。
3. **既无被依赖又无对外价值?** 无(M1 被 M2~M5 依赖;M6 被全部消费)。
4. **迭代需求:每条改动能指认触发 FR 与受影响历史接口?** C1~C14 每行都有"触发 FR"与"关联历史"两列。
5. **产品简化评审(OPT-039)**:用户价值 = 主链路复活(默认 compat,开箱可发)+ 错误从"裸异常串进气泡"变成"一句能看懂的原因";工程简单 = 6 个模块、零新依赖、门面保签名(调用方 8 处不改)、通道开关一个键。**可撤销/回滚**:`llm_channel=ollama` 一键回退整条通道;`LLM_IMAGE_GATE_STRICT=false` 回退图片 strip;`LLM_MAX_TOKENS_FLOOR` 可调。**无平行状态机**(通道选择是无状态函数 + 现读配置)。**最小闭环**:先跑通"文本 + 工具调用"(AC-1/2/3/5/6),再上门禁与 429 语义(AC-9/10),plan 阶段按此排序。

## 受影响模块新版设计索引(Phase 5 产出)

| 模块 | 新版文档 | 替换基线 |
|---|---|---|
| llm-channel | `R-020/modules/llm-channel.md` | 无(新建;基线未在册) |
| model-manager | `R-020/modules/model-manager.md` | 无(新建;基线未在册) |
| llm-service | `R-020/modules/llm-service.md` | 无(新建;基线未在册) |
| agent-llm | `R-020/modules/agent-llm.md` | 无(新建;基线未在册) |
| chat-service | `R-020/modules/chat-service.md` | 增量覆盖 `design/modules/chat-direct-weather.md`(调用路)与 `chat-image.md`(strip 分支 D-402)的**受影响条目** |
| observability-llm | `R-020/modules/observability-llm.md` | 增量覆盖 `design/modules/observability.md` 的域清单(新增 `llm` 域) |