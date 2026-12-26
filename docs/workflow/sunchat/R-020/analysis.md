# R-020 代码分析

> 铁律:每条结论必须带证据;每条证据必须忠于原文;查不到写"未找到(检索式:…)",禁止臆造行号/SHA。

## A-1 LLM 调用面与 :11435 兼容能力取证 — 2026-12-24

状态: closed
用途: 为 R-020(补 OpenAI 兼容通道)确定改动面、通道能力边界与风险
检索范围: `backend/app/**`(Grep + Read)、`backend/data/model_config.json`、`backend/.env`(仅键名)、
`docs/workflow/sunchat/{INDEX.md,baseline.md,design/overview.md}`、git log、运行时 HTTP 探测(:11434 / :11435 / :8300)

### 证据

| # | 标签 | 出处 | 摘录/摘要 |
|---|---|---|---|
| E1 | [CODE] | `backend/app/core/llm.py`(全 216 行 Read) | `ollama_service = OllamaService()` 模块级单例;请求 `POST {settings.LLM_API_URL}/api/chat`,自解 `data: {...}` 行;`stream` 与 `chat` 两路;`options` 传 `temperature`/`num_ctx` |
| E2 | [CODE] | `backend/app/core/model_manager.py` | `resolve_chat_model()` 读 `settings.MODEL_CONFIG_PATH` 的 `chat_model` 覆盖 `settings.LLM_MODEL`;`is_available()`/`_get_available_models()` 打 `/api/tags`;`supports_vision()` 打 `/api/show` |
| E3 | [CODE] | `backend/app/config.py:18-19` | `LLM_API_URL: str = "http://localhost:11434"`、`LLM_MODEL: str = "qwen2.5:7b"`(代码默认值,当前生效) |
| E4 | [RUN] | `cat backend/.env`(201 B,gitignore `.gitignore:28`) | 文件存在但**无任何** `LLM_*`/`EMBEDDING_*`/`MODEL_*`/`APP_*` 键 → 无环境覆盖,生效值即代码默认值 |
| E5 | [RUN] | `GET http://localhost:11435/v1/models` | `{"object":"list","data":[{"id":"local","object":"model","created":0,"owned_by":"local-llm-manager"}]}` — OpenAI 形状,单模型 `local` |
| E6 | [RUN] | `GET http://localhost:11435/api/tags` | **HTTP 404** `{"error": {"message": "unknown path: /api/tags", "type": "not_found"}}` |
| E7 | [RUN] | `POST http://localhost:11435/api/show` | **HTTP 404** `{"error": {"message": "unknown path: /api/show", "type": "not_found"}}` |
| E8 | [RUN] | `GET http://localhost:11435/models` | 返回与 `/v1/models` **逐字节相同**的 OpenAI 形状(非 Ollama `{"models":[…]}`) |
| E9 | [RUN] | `POST :11435/v1/chat/completions` `{temperature:0.1,max_tokens:8,…}` | HTTP 200,`message.content == ''`,`usage {'completion_tokens': 8, 'prompt_tokens': 56}` — 8 token 全被 `reasoning_content` 吃掉,可见回答为空 |
| E10 | [RUN] | `POST :11435/v1/chat/completions`(image_url 内容) | HTTP 500 `{"error":{"code":500,"message":"image input is not supported - hint: … you may need to provide the mmproj"}}` |
| E11 | [RUN] | `POST :11435/v1/embeddings` | `{"error":{"message":"unknown path: /v1/embeddings","type":"not_found"}}`;`POST :8300/v1/embeddings` → HTTP 501 `"This server does not support embeddings. Start it with --embeddings"` |
| E12 | [RUN] | `cat backend/data/model_config.json` | `{"chat_model": "metalspork/qwen3.8-flash-next-ud:UD-Q4_K_XL", "embedding_model": "bge-m3", "vector_store_model": "nomic-embed-text"}` |
| E13 | [RUN] | `GET :11434/api/tags` / `POST :11434/api/chat` | `{"models":[]}` / `404 {"error":"model 'qwen2.5' not found"}`(真 Ollama 进程在,pid 3983,空库存) |
| E14 | [RUN] | `POST :11435/v1/chat/completions` + `tools`+`tool_choice:"auto"` | HTTP 200;`message` 键 `['role','content','reasoning_content','tool_calls']`;`tool_calls[0].function` = `{"name":"weather","arguments":"{\"city\":\"北京\"}"}`;`content: ''`;`finish_reason: "tool_calls"` |
| E15 | [RUN] | `POST :11435/v1/chat/completions` `stream:true` | HTTP 200,标准 OpenAI SSE:`object:"chat.completion.chunk"` 逐帧,末帧 `finish_reason:"stop"` + `delta:{}`,随后 `data: [DONE]`;末帧带 `timings{predicted_n:265, draft_n:250, draft_n_accepted:139, predicted_per_second:90.83}`(可见答案仅占极小比例) |
| E16 | [CODE] | Grep `openai|/v1/chat/completions|compatible` @ `backend/` | 仅命中 function-calling schema 辅助:`core/agent/tools.py:3,159-161 get_openai_tool_schemas`、`core/agent/schema.py:76 to_openai_format`、`core/agent/agent.py:15,71`;`core/agent/llm.py:30` docstring 称"tool_calls 原样透传(Ollama 已兼容 OpenAI 格式)"。**未找到**任何 OpenAI 兼容 HTTP 传输实现(检索式:`v1/chat/completions`) |
| E17 | [GIT] | `git log --oneline -3` | HEAD `fa44e299` "docs(R-019) push 记账";工作区仅 1 个未跟踪文件 `docs/优化方案-聊天主链路-聊天界面-20261223.md` |
| E18 | [DESIGN] | `docs/workflow/sunchat/INDEX.md:3,31-34,40-42` | 第 3 行仍写 R-019"plan_confirmed 已过→execute"(已陈旧);active 需求 4 条(R-016 execute 2/3、R-017 7/8、R-018 4/6、R-019 6/6);遗留提示原建议"该项若立项为 R-020"指 `core/video.py` 朝向归一化 |

> 未找到项:未找到(检索式:`backend/` Grep `LLM_PROVIDER|provider_channel|chat_backend`)现有通道开关;未找到(检索式:`/home/user/miniconda3` 之外)`pyvenv.cfg` 项目虚拟环境。

> 路径校正(2026-12-26,架构阶段复核):E1/E2 的出处应写 **`backend/core/llm.py`** 与 **`backend/core/model_manager.py`** —— 仓内布局是 `backend/core/…` 与 `backend/app/config.py` 并列,`find backend -name llm.py` 只命中 `backend/core/llm.py` 与 `backend/core/agent/llm.py`。行号与摘录内容不变,A-2 起按真路径引用。

### 结论

| # | 结论 | 依赖证据# |
|---|---|---|
| C1 | P0 主链路失效的根因是"代码默认端点 :11434 + 该 Ollama 空库存",非环境变量所致;`.env` 无相关键 | E3, E4, E13 |
| C2 | 把 `LLM_API_URL` 直接改指 :11435 **不可行**:`/api/tags`、`/api/show` 在 :11435 返回 404,`is_available()`、模型清单、`supports_vision()` 会全部失效 | E2, E6, E7, E8 |
| C3 | :11435 提供的是标准 OpenAI 形状(单模型 `local`),需要通道抽象而非 URL 替换 | E5, E8 |
| C4 | 文本对话(含流式)与 Agent 工具调用在 :11435 上可用,可迁;`get_openai_tool_schemas` 产出可直接消费 | E14, E15 |
| C5 | 图片对话(R-008/R-010 路)与嵌入在两服务上均无可用提供方,不能随本次静默迁移 | E10, E11 |
| C6 | `max_tokens` 预算含 reasoning token,沿用低值会拿到空可见回答;`reasoning_content` 必须显式决定丢弃或展示,不得并入正文 | E9, E15 |
| C7 | 运行时模型标识 `org/name:tag` 与 compat 侧 `local` 不一致,需要映射;`model_config.json` 是既有运行时覆盖机制,可作为通道选择的参照 | E2, E5, E12 |
| C8 | OpenAI 兼容传输在 backend 是全新代码,无既有实现可复用 | E16 |

判据可靠性提示: C1–C6、C8 基于运行时实测(E4–E16 为直接观测/逐字摘录),可靠性高;C7 的映射必要性成立,但"映射到哪个名字"取决于用户侧 `local-llm-manager` 的模型登记方式,属待澄清。

### 假设(无证据,不得作为改动依据)

- 假设::11435 的 `local` 背后即 `model_config.json` 里那个 `qwen3.8-flash-next-ud` 量化。
  验证方法:向 `local-llm-manager` 的控制面/日志核对当前加载的 gguf;或比对 `:8300` 上 `llama-server` 的模型名与 :11435 加载来源。
- 假设:用户希望 :11434 的 Ollama 保留(不卸载),图片/嵌入将来由带 mmproj + `--embeddings` 的实例承接。
  验证方法:Q-2 直接向用户确认。

### 矛盾归因

INDEX.md:42 原把"`core/video.py` 朝向归一化"预指为 R-020,而 R-020 已按 INDEX 自增规则分配给本次兼容通道 → 编号冲突由"预指非正式分配"造成,已在 INDEX 改指 R-021 消除。

---

## A-2 冻结前补充取证与其校正 — 2026-12-24(夜)~2026-12-26

状态: closed
用途: 兑现 `requirements.md` 对 `A-1/E19~E23` 的引用(冻结件引用了从未入档的证据编号),并校正其中被复测推翻的部分
检索范围: `:11435`/`:8300` 运行时 HTTP 探针(curl + `/tmp/probe_r020{,b,c}.py`)、`backend/core/llm.py`(Read 52-216)、
`backend/services/chat_service.py`(Grep 调用方)、`/home/user/Documents/qwencoder/local-llm-manager/`(Grep)、
本会话转录 `1d99125e-….jsonl`(一手 tool_result 溯源)、全仓 + 全转录 grep(归因溯源)

> 入档说明: E19~E23 的**一手输出**产生于 2026-12-24 夜的三个探针脚本,当时只存在于会话回读里、未写进本文件;
> 2026-12-26 从转录逐条取回原文(`tool_result` 块,L9710/L9732/L9754)并原样摘录,另加 12-26 重启后的复测(E24/E26)。

### 证据

| # | 标签 | 出处 | 摘录/摘要 |
|---|---|---|---|
| E19 | [RUN] | 12-24 非流式探针(`/tmp/probe_r020.py`) | `POST :11435/v1/chat/completions` → `status=200 t=0.9`;`keys_msg=['role','content','reasoning_content']`;`finish=stop`;`usage={'completion_tokens': 35, 'prompt_tokens': 57, 'total_tokens': 92, 'prompt_tokens_details': {'cached_tokens': 0}}`;顶层键 `['choices','created','model','system_fingerprint','object','usage','id','timings']` — **响应体内无任何 `service` 字段** |
| E20 | [RUN] | 同探针 流式路 | `status=200 t=0.36`,`n_chunks=23`,`has_done=True`;末帧键 `['choices','created','id','model','system_fingerprint','object','timings']`,**`last.usage=<MISSING>`**、`chunks_with_usage=0`;`last.timings={"cache_n":42,"prompt_n":15,…,"predicted_n":24,…}`;末帧 `choices0={"finish_reason":"stop","index":0,"delta":{}}` |
| E21 | [RUN] | 12-24 并发探针 n=4(非流式,`/tmp/probe_r020b.py`) | `concurrent n=4 wall=16.1s`;四路 `status=200`(t=12.49/3.78/12.26/16.12);`E22 codes=[200, 200, 200, 200] n_429=0`;其中一路 `finish_reason:"length"` |
| E22 | [CODE] | `backend/core/llm.py`(216 行,Read 52-216) | 四条 LLM 出口**全部只有 `resp.raise_for_status()`,无任何状态码分支**:`chat` 70-72、`generate` 流式 109-125 / 非流式 128-136、`generate_detailed` 158-173、`chat_stream` 189-191。可见回答污染机制有两条:流式 `generate(raise_on_error=False)` 在 **124 行** `yield f"\n[Error: {e}]"` 把裸异常串(含状态码 + **我方请求 URL**)送进可见流;非流式 `generate` 在 **136 行** `return ""` 静默返回空回答 |
| E23 | [RUN] | 12-24 错误路径探针(`/tmp/probe_r020b.py` + `c.py`) | `GET /api/tags` → 404 `{"error": {"message": "unknown path: /api/tags", "type": "not_found"}}`;图片输入 → 500 `{"error":{"code":500,"message":"image input is not supported - hint: if this is unexpected, you may need to provide the mmproj","type":"server_error"}}`;两体**均无 `service` 字段**;响应头 `Server: local-llm-gateway/1.0 Python/3.10.14`;另 `model:"no-such-model"` 非流式探针 → **200**(`content:""`、`finish_reason:"length"`、`model:"local"`,即当时未知模型名被静默承接) |
| E24 | [RUN] | 12-24 并发 n=8(流式)+ **12-26 重启后 8 路并发流式复测** | 12-24:`CONC8 n=8 wall=1.2s codes=[200×8] n429=0`;12-26(8 路 `stream:true`、`max_tokens:900`):全 200,t=7.59/9.36/9.84/10.57/13.11/15.70/16.09/18.05s,**`n429=0`** — 两度均未复现 429 |
| E25 | [RUN] | 429 与 `service:` 归因溯源(全仓 + 全转录 grep) | 检索式:`grep -rn 'slot busy\|failed to schedule future\|service: :8300'` @ `/home/user/Documents/SunChat`(md/py/json 全量)、@ `local-llm-manager`(md/py/yaml)、`grep -rl` @ `/home/user/.qoder-cn/projects/**/*.jsonl`;磁盘命中**只有** R-020 自己的 `decisions.md:26`(D-020-014)与 `requirements.md:26,46,84,96,98,113`;`failed to schedule future slots` 只出现在转录的**压缩摘要/thinking 文本块**(`isCompactSummary` 及其派生),**无一条一手 `tool_result`** ⇒ 两项归因均为经摘要转述的二次断言 |
| E26 | [RUN] | **12-26 复测**(机器 23:02 重启后;llama-server pid 4748、local-llm-manager pid 4623、uvicorn pid 1271) | ① 图片输入(8×8 纯红 PNG data URI)→ **HTTP 200** `t=0.41s`,`content:"这张图是纯红色。"`、`reasoning_content` 非空、`usage.completion_tokens=35` **==** `timings.predicted_n=35`;llama-server 命令行含 `--mmproj …/mmproj-Qwen4-35B-A3B-BF16.gguf`、`--spec-type draft-mtp --spec-draft-n-max 2`、`--ctx-size 524288`、`--alias qwen4-35b-uncensored-adq6`;② 未知模型名 `no-such-model` → **404** `unknown_model`,`message:"unknown model: no-such-model; 已登记:nemochonk-nano-mxfp4、qwen3.8-flash-next-mtp、qwen3.8-flash-next-xl、qwen4-35b-uncensored、qwen4-35b-uncensored-adq6"` + `candidates:[同 5 项]`;③ `/v1/models` 仍只发布 `{"id":"local"}`;④ `tool_choice:"required"` → 200 `t=1.06s`、`finish_reason:"tool_calls"`、`tool_calls[0].function={"name":"get_weather","arguments":"{\"city\":\"北京\"}"}`、`completion_tokens=49` **==** `predicted_n=49`、`content:""`;⑤ 流式复测 45 帧 + `[DONE]`,末帧无 `usage`、`timings.predicted_n=44` 而可见正文仅"好的" |
| E27 | [CODE] | `backend/services/chat_service.py` + 轻调用方(Grep `chat_stream\|ollama_service\.\|raise_on_error`) | 主聊天链路四个调用面:`chat_service.py:604` → `chat_stream(...)`(异常 log+上抛)、`:178` → `generate(..., stream=True)`、`:174` → `generate(...)`、`:541` → `chat(...)`;三者均未传 `raise_on_error` ⇒ 走默认 `False`,即 `:178` 的流式路命中 E22 的 124 行 `[Error: …]` 分支;轻调用 `core/memory_router.py:87`、`core/memory_extractor.py:61`、`services/search_service.py:138`、`services/knowledge_service.py:440` 亦走 `generate` |

> 未找到项:未找到(检索式:`grep -rn 'service:' --include=*.py` @ `local-llm-manager/app.py,modules/`)任何产生 `service: <port> (<name>)` 标注的源码;未找到(检索式:`slot busy` @ `local-llm-manager` md/py/yaml)429 繁忙语义的仓内文档记载。

### 结论

| # | 结论 | 依赖证据# |
|---|---|---|
| C9 | **reasoning token 计数公式必须重定**:流式末帧无 `usage`(唯一观测量 `timings.predicted_n`);非流式 `usage.completion_tokens` **已含 reasoning**(35/35、49/49 两组实测逐值相等)⇒ 冻结件 AC-6 举例的 `predicted_n − completion_tokens` **恒为 0**,该示例作废。可用观测量只有 `predicted_n` 与 `completion_tokens` 两个总量,拆出 reasoning 份额需要"可见 token 计数"(分词器或逐帧累计),属方案阶段定形项 | E19, E20, E26①④⑤ |
| C10 | **`service: :8300 (llama-server)` 回显无一手证据**:12-24 与 12-26 的 404/500 响应体都不含 `service` 字段,溯源只命中 R-020 自身文档与摘要文本 ⇒ 该归因降级为**假设**。AC-4 的收紧(端点判定取我方适配层实际发起的 URL)**结论仍成立**,但依据换为三条可回读事实:网关包装可见于响应头 `Server: local-llm-gateway/1.0`(E23)、异常串里的 URL 正是我方发起值(E22/E27)、上游对模型名可静默改写或改写拒绝(E23 vs E26② 两日行为不一致)⇒ 任何上游回显都不可作为归因依据 | E19, E22, E23, E25, E26②, E27 |
| C11 | **429 在本机未复现**(12-24 n=4 与 n=8、12-26 n=8 三度 `n429=0`);FR-12 的成立依据由"实测到 429"改为**代码事实**:四条出口无状态码分支 ⇒ 任何非 2xx(429/5xx/超时)在流式路变成 `[Error: …]` 进用户气泡、在非流式路变成 `""` 静默空回答。FR-12 保留为 P1 防御性需求,AC-10 的运行时验证方式由"并发打满 :8300 复现"改为"单测注入 429/5xx" | E21, E22, E24, E25, E27 |
| C12 | **图片输入在 12-26 已可用**:llama-server 现带 `--mmproj`,图片探针 200 且答对颜色 ⇒ A-1/E10 的"两服务均无图片提供方"是**时点事实**而非通道固有属性。FR-11 的能力门禁**不得硬编码**"兼容通道无图片能力",判定来源(能力探测 / 配置声明)由方案阶段定形;AC-9 的运行时验证改为在"能力判定为不支持"的通道或配置下实测。R-020 范围不变(仍不移植图片路),图片迁移留作后续需求 | E10, E23, E26① |
| C13 | **模型名映射必须我方显式判定**:上游对未知模型名的行为两日不一致(12-24 静默 200 由 `local` 承接、12-26 显式 404 + 5 个 `candidates`),而 `/v1/models` 两度都只发布 `local` ⇒ 不能依赖上游拒绝;登记名 5 项可作为映射表设计输入。另:当前加载的是 `qwen4-35b-uncensored-adq6`,而 `model_config.json` 的 `chat_model` 是 `metalspork/qwen3.8-flash-next-ud:UD-Q4_K_XL` ⇒ A-1 假设①(`local` 背后即配置里那个量化)**被推翻** | E5, E12, E23, E26②③ |
| C14 | **改造点须覆盖四个调用面**:`chat_service.py:174/178/541/604`(主链路)+ 四处轻调用 `generate`;FR-8/FR-11/FR-12 的错误语义与能力门禁若只改 `core/llm.py` 而不看调用方默认参数(`raise_on_error=False`),用户可见形态不会真正改变 | E22, E27 |

### 假设(A-2 新增/降级,不得作为改动依据)

- 假设(降级,原记为实测)::8300 在并发下返回 429 `server is busy: llama-server slot busy` / `{"error":{"code":429,"message":"server is busy, failed to schedule future slots","type":"unavailable"}}`。
  三度并发探测均未复现(E21/E24);来源为压缩摘要转述(E25)。验证方法:在 `--parallel 1` 或 slot 占满的实例上并发复测,或查 llama-server 侧日志。
- 假设(降级,原记为实测):`tool_choice:"required"` 与图片 500 的响应体里出现 `service: :8300 (llama-server)`。
  两条路径的错误体均已逐字摘录且不含该字段(E19/E23),`local-llm-manager` 源码里也找不到产生该标注的位置(E25 未找到项)。验证方法:在能触发该回显的实例/版本上重取响应体原文。
- 假设(12-26 新):图片路在兼容通道上**已可用**,故 R-020 之后可能值得单立需求把图片/视频对话迁到兼容通道。
  验证方法:方案阶段确定能力判定来源后,用一张真实照片走 `/m` 全链路核对(本轮只用了 8×8 纯色 PNG)。

### 矛盾归因(A-2)

`requirements.md:26,46,84,96` 与 `decisions.md:26`(D-020-014)引用 `A-1/E19~E23` 作为 429、`service:` 回显与 reasoning 计数来源的证据,而 `analysis.md` 只有 E1–E18 —— 这批探针的一手输出当时只存在于会话回读中,**未经 analysis.md 入档就被写进了冻结件**(违反硬规则 9"分析结论落 analysis.md 入档"与硬规则 15 的可回读要求)。成因是压缩摘要把"摘要里的断言"当成了"已取证的事实"。校正三步:① 本节把一手输出原样入档(E19~E27)并标注溯源方式;② 被复测推翻的两项归因在 `requirements.md` 与 D-020-016 里降级为假设、AC-4/AC-6/AC-10 的依据与验证方式相应改写;③ 范围性结论(图片已可用、模型名映射)登记为风险 R-10,留给方案阶段处置,不在需求层扩大范围。
