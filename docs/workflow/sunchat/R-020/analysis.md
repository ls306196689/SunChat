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
