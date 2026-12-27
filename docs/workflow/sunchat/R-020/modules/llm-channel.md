# 模块: llm-channel(通道抽象 + OpenAI 兼容传输)

状态: draft r1 | 修订轮次: r1 | 日期: 2026-12-27 | 触发: R-020/FR-1,2,3,5,6,7,8,9,10,12 | 上级: `R-020/design-change.md` r1(M1,C1~C4,C13)

## 修订记录

| 版本 | 日期 | 变更 | 触发 |
|---|---|---|---|
| r1 | 2026-12-27 | 初稿 | architecture_confirmed(D-020-018),Phase 5 逐模块设计第 1 个 |

## 对外接口

文件布局(新增包 `backend/core/channels/`):

```
core/channels/
├── __init__.py    # get_channel / active_channel_name / resolve_channel / 对外重导出
├── base.py        # LLMChannel(接口)、ChannelResult、ChannelCaps、LLMError 家族、_http
├── ollama.py      # OllamaChannel
└── compat.py      # OpenAICompatChannel
```

### 数据结构(可独立阅读)

```python
# base.py
@dataclass(frozen=True)
class ChannelCaps:
    vision: bool          # 图片/视频输入能力
    tools: bool           # function calling 能力
    embeddings: bool      # 向量嵌入能力

@dataclass
class ChannelResult:
    content: str                      # 可见正文(reasoning_content 已剔除,绝不并入)
    finish_reason: str | None         # stop | length | tool_calls | …
    model: str                        # 响应回显的 model 字段
    usage: dict | None                # {"prompt_tokens":int,"completion_tokens":int} | None(流式常缺省)
    predicted_n: int | None           # timings.predicted_n(流式唯一 token 观测量)
    reasoning_chars: int              # 累计 reasoning 字符数(正文丢弃,只计数)
    elapsed_ms: float
    raw_keys: list[str]               # 响应顶层键,诊断用
```

### 通道接口

```python
class LLMChannel(ABC):
    name: str          # "ollama" | "openai_compatible"
    base_url: str      # 我方配置值(错误文案与 evt 一律取此值,绝不取上游回显)

    def capabilities(self) -> ChannelCaps: ...
    def list_models(self) -> list[str]: ...      # 兼容 → /v1/models 的 data[].id;ollama → /api/tags 的 models[].name
    def is_available(self) -> bool: ...          # 探活(结果由 M2 缓存,本模块只给原始判定)
    def chat(self, messages, *, model, temperature,
             timeout=None, tools=None, tool_choice=None,
             max_tokens=None, stream=False
    ) -> ChannelResult | Iterator[str]: ...      # stream=True → 逐块可见文本的生成器
```

### 错误类型家族

```python
class LLMError(Exception):
    channel: str; base_url: str; model: str
    status: int | None; summary: str; elapsed_ms: float
    def user_message(self) -> str: ...   # 一句话:通道 + 我方端点 + 原因
class LLMUnavailableError(LLMError): ...  # 连接失败 / 路径 404 / 模型未加载 / 发布集校验未命中
class LLMBusyError(LLMError): ...         # HTTP 429
class LLMEmptyContentError(LLMError): ... # 200 但可见 content 为空
class LLMCapabilityError(LLMError): ...   # 能力门禁命中(缺 vision/tools/embeddings)
```

### 通道选择与实例

```python
def resolve_channel() -> str: ...        # 每调用现读 data/model_config.json 的 llm_channel
                                         # 缺键/文件不存在/解析失败/取值非法 → LLM_CHANNEL_DEFAULT +(evt fallback=true)
def get_channel() -> LLMChannel: ...     # 按通道名单例缓存,无请求级状态
def active_channel_name() -> str: ...    # 上次 resolve 的结果(仅供日志与诊断)
```

## 能力说明

- **提供**:
  - 两种传输:Ollama 原生(`POST {base}/api/chat` + NDJSON 式 SSE)与 OpenAI 兼容(`POST {base}/v1/chat/completions` + 标准 SSE);两种清单探测(`/api/tags`、`/v1/models`)。
  - 流式与非流式的**统一结果形状**(`ChannelResult`),上层(M3/M4/M5)不感知传输差异(FR-2)。
  - `reasoning_content` 的**丢弃 + 字符计数**;`tool_calls[].function.{name,arguments}` 原样透传;非 2xx 的**状态码归类**与 `user_message()` 可读文案。
  - 通道选择的**现读**与回退留痕(`evt=llm.channel`)。
- **不提供**:
  - 不认识会话、消息落库、历史窗口、Agent 编排、工具执行(这些属于 M4/M5)。
  - 不做模型名映射(交给 M2 的 `resolve_chat_model`);本模块只做"发布集校验"的兜底。
  - 不做重试、不做排队(429 只归类为 `LLMBusyError`,是否重试由上层决定)。
  - 不做向量嵌入传输(嵌入路仍走 `EMBEDDING_API_URL`,本次不移植)。
  - 不记录消息正文、图片数据、密钥值。

## 内部关键逻辑

1. **通道选择(FR-10/AC-8)**:`resolve_channel()` 每调用 `open+json.load` 读 `llm_channel`;取值仅 `ollama` / `openai_compatible` 两个枚举。**无 TTL 缓存**(AC-8 的"保存后下一条消息即生效"不允许"最多 N 秒不生效"的竞态);文件读取是 µs 级。失败分支:键缺失/文件不存在/半截 JSON/非法取值 → 回退 `LLM_CHANNEL_DEFAULT` 并落 `evt=llm.channel`(含 `fallback=true`、`source`、生效值、端点),**不静默改用别的值**。
2. **会话归属(防环)**:全局 `requests.Session` `_http` 由 **M1** 持有(`base.py`),M3 的 `core/llm.py` 以**别名重导出**(`core/llm.py: _http = channels._http`),M4 现有的 `from core.llm import _http` 不用改。这样 M1 只依赖 `config`/`logger`/`model_config.json`,不回调 M3,M1↔M3 不形成环。
3. **Ollama 通道(C2/AC-3)**:请求体**原样**为 `{model, messages, temperature, stream}` —— **不发送 `max_tokens`**;`max_tokens` 参数在该通道被忽略;响应按既有 `iter_lines` 逐行解析,取 `message.content`;`list_models`→`/api/tags`、`is_available`→状态码 200、`supports_vision`→`/api/show` capabilities 含 `vision`(能力缓存由 M2 保留)。
4. **compat 通道(C3)**:请求体 `{model, messages, temperature, stream, max_tokens[, tools, tool_choice]}`;`max_tokens = max(入参或 0, LLM_MAX_TOKENS_FLOOR)`(默认 4096,AC-2 三档边界单测)。流式解析:
   - 逐帧 `choices[0].delta.content` yield(**只 yield 可见文本**);`delta.reasoning_content` 累计字符数,**不 yield、不并入 content**(FR-5/Q-3)。
   - 收尾识别 `data: [DONE]`;末帧读 `finish_reason` 与 `timings.predicted_n`;`usage` 在流式末帧**常缺省**(A-2/E20,`chunks_with_usage=0`),故不把它当必备字段。
   - 非流式:取 `choices[0].message.{content,reasoning_content,tool_calls}` + 顶层 `usage`/`timings`;`reasoning_chars` 同样只计数。
   - `tool_calls` 的 `function.arguments` 是 JSON 字符串,**原样回传**,不在本模块解析(交给 M4)。
5. **发布集校验(FR-4 兜底)**:`chat()` 收到的 `model` 必须 ∈ 本次 `list_models()` 的发布集(利用 M2 已做的缓存结果,不另发请求);不在集内 → `LLMUnavailableError`。**不依赖上游拒绝**:A-2/E23 vs E26② 证明未知模型名两日行为不一致(12-24 静默 200、12-26 显式 404)。
6. **非 2xx 归类(FR-8/FR-12)**:连接异常/超时 → `LLMUnavailableError`;HTTP 404 → `LLMUnavailableError`(路径不存在或模型未加载,摘要区分);HTTP 429 → `LLMBusyError`;其他 5xx → `LLMError`;200 但可见 content 为空 → `LLMEmptyContentError`。各带 `channel`/`base_url`/`status`/`summary`/`elapsed_ms`,**绝不把上游错误体或裸异常串直接下发**。
7. **归因规则(AC-4/日志设计第 1 条)**:`base_url` 与 `name` 一律取**我方配置值**。上游响应头 `Server: local-llm-gateway/1.0` 与传闻中的 `service:` 标注**都不采信**(A-2/C10:后者经复测未在一手响应体中出现,已降级为假设)。
8. **能力声明(FR-9/FR-11)**:`capabilities()` 的缺省 — ollama 通道:vision 走 `/api/show` 探测结果、tools 走名称启发式、embeddings 走清单名启发式(保持现状);compat 通道: **`vision=false`、`tools=true`、`embeddings=false`**,可由 `model_config.json` 的可选键 `llm_channel_capabilities` 覆盖(用于 mmproj 已加载的实例,A-2/C12 与风险 R-15)。`tools=true` 的依据是实测 `tool_choice:"required"` 正常返回 `tool_calls`(A-1/E14、A-2/E26④)。
9. **日志接线**:`evt=llm.channel`(值变化时一条)、`evt=llm.request`(M3 收尾时补齐)、`evt=llm.failure`、`evt=llm.catalog`。字段净化沿用 `log_event`;`evt=` 行永不聚合;探活降噪沿用 M2 的边沿触发。

## 依赖

| 模块 | 使用的接口名 | 其文档 |
|---|---|---|
| app/config | `settings.LLM_COMPAT_API_URL`、`LLM_CHANNEL_DEFAULT`、`LLM_MAX_TOKENS_FLOOR`、`LLM_IMAGE_GATE_STRICT`、`LLM_COMPAT_API_KEY`(只记存在性)、`settings.MODEL_CONFIG_PATH` | `backend/app/config.py`(C13) |
| data/model_config.json | `llm_channel`(通道开关)、`llm_channel_capabilities`(能力覆盖,可选)、`chat_model` 等既有键(只读,不写) | `R-020/design-change.md` C7/C13 |
| utils/logger | `log_event(logger, domain="llm", action, result, **fields)`、`get_logger` | `design/modules/observability.md`(基线,横切) |
| requests(第三方,既有) | `Session`、`post/get`、`Response.raise_for_status` | 无(既有依赖) |
| M3 llm-service(反向别名) | `core/llm.py` 重导出 `_http`(会话对象) | `R-020/modules/llm-service.md` |

> 归属澄清(D-020-019):会话 `_http` 由本模块持有、M3 别名重导出,是为了守住"M1 不回调 M3"的无环约束;不改变 design-change.md r1 已确认的任何接口、范围与用户裁定,属 Phase 5 的模块级细化。
