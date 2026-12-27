# 模块: model-manager(按通道探测 + 模型名映射 + 配置持久化)

状态: draft r1 | 修订轮次: r1 | 日期: 2026-12-27 | 触发: R-020/FR-3,4,9,10 | 上级: `R-020/design-change.md` r1(M2,C6,C7)

## 修订记录

| 版本 | 日期 | 变更 | 触发 |
|---|---|---|---|
| r1 | 2026-12-27 | 初稿 | M1 llm-channel 已确认(D-020-020),Phase 5 逐模块设计第 2 个 |

## 对外接口

文件:`backend/core/model_manager.py`(349 行,全局单例 `model_manager`)。**除标注"修改"的项外,签名与返回形状全部不变**。

| 接口 | 签名 | 变更 |
|---|---|---|
| 可用模型列表 | `get_available_models(force_refresh: bool = False) -> List[Dict]` | **修改**:走当前通道;`name` 键必须保留(兼容 `_is_chat_model`/`_model_exists` 现有消费),compat 侧条目为 `{"name": id, "id": id, "object":"model", "raw": 原条目}` |
| 探活 | `is_available() -> bool` | **修改**:走当前通道;TTL(`HEALTH_AVAIL_TTL=30`)、`invalidate_availability_cache()`、边沿翻转才 info 一条(其余 debug)全部保留 |
| vision 能力 | `supports_vision(model_name: Optional[str] = None) -> bool` | **修改**:优先取通道 `capabilities().vision`;ollama 通道回退 `/api/show` 探测;300s 缓存保留 |
| 聊天模型解析 | `resolve_chat_model(requested: Optional[str] = None) -> str` | **修改**:增名称映射层(见下);**ollama 通道保持现状优先级与兜底不变**(AC-3 回归) |
| 嵌入模型解析 | `resolve_embedding_model(requested=None) -> str` | 不变(嵌入路本次不移植) |
| 分类与存在性 | `get_chat_models()` / `get_embedding_models()` / `_model_exists(name)` / `_is_chat_model` / `_is_embedding_model` | 不变(消费 `name` 键) |
| 运行时切换 | `set_chat_model(name)` / `set_embedding_model(name)` / `set_vector_store_model(name)` | **内部修改**:写回改为保留未知键(C7);签名与返回值不变 |
| 状态 | `get_status() -> Dict` | **增**顶层 `"channel": <name>`;其余键不变(`/models` 路由只增不改) |

### 名称映射层(FR-4 的核心,compat 通道专用)

```python
def _map_compat_model(requested_or_configured: str | None) -> str:
    """返回必须 ∈ /v1/models 发布集的 model 字段值;映射不到 → 抛 LLMUnavailableError。"""
```

解析顺序(逐级,命中即止):

1. `model_config.json` 的可选键 **`llm_channel_model`**(显式指定 compat 侧 id);
2. 发布集**恰好 1 个** id(当前实测只有 `local`)→ 取该 id;
3. 配置名在发布集中**精确命中**(多模型实例时);
4. 以上都不命中 → **显式失败** `LLMUnavailableError`(摘要含配置名与发布集),**不静默回退到 `local`**(A-2/E23:上游曾静默 200 承接未知名,我方必须自己拒)。

## 能力说明

- **提供**:
  - 按当前通道探测模型清单、探活、vision 能力(不再硬编码 `/api/tags`、`/api/show` —— AC-5 的机械落点)。
  - compat 侧模型名映射 + 发布集校验,映射失败显式拒绝。
  - 运行时模型选择持久化,**写回时保留 `model_config.json` 中的未知键**(含 `llm_channel`、`llm_channel_capabilities`、`llm_channel_model`)。
  - `get_status()` 暴露当前通道名。
- **不提供**:
  - 不做传输(交给 M1)、不做会话/编排。
  - 不改嵌入模型解析与向量库一致性逻辑(`rebuild_required` 等现状保留)。
  - 不引入新的缓存层(现有 TTL 语义原样保留)。

## 内部关键逻辑

1. **探测路径通道化(FR-3/AC-5)**:`get_available_models` / `is_available` / `supports_vision` 改为调 `get_channel().list_models()` / `.is_available()` / `.capabilities()`;compat 通道下**不再发出 `/api/tags`、`/api/show`**。清单探测落 `evt=llm.catalog`(路径、数量、耗时,失败记返回码与体摘要)。
2. **缓存语义不变**:可用列表 TTL(`MODEL_CACHE_TTL=30`)、探活 TTL(`HEALTH_AVAIL_TTL=30`,含失败结果)、vision 缓存(300s)均保留;`set_chat_model`/`set_embedding_model` 的 `_available_cache = None` + `invalidate_availability_cache()` 行为不变 —— 换通道时也要同样失效(通道切换落 `evt=llm.channel` 时顺带失效可用列表缓存)。
3. **映射层落点**:`resolve_chat_model()` 在"请求指定 → 运行时切换值 → 配置值"三级之后、"自动探测"之前插入映射判断;只有 `get_channel().name == "openai_compatible"` 时才走 `_map_compat_model`,ollama 通道原样走现有逻辑(含 `DEFAULT_CHAT_FALLBACK="qwen2.5:7b"` 兜底)。
4. **持久化防抹键(R-11/C7)**:`_load_config()` 除读三键外,保存**整个原始 dict**到 `self._raw_config`;`_save_config()` 在 `dict(self._raw_config)` 副本上更新 `chat_model`/`embedding_model`/`vector_store_model` 后写回。单测:预置含 `llm_channel` 的配置 → 调 `set_chat_model` → 回读断言 `llm_channel` 仍在。
5. **探活降噪不变**(R-006/R-013):结果不变静默 debug,状态翻转才 `log_event(logger,"model","availability",…)` 一条。
6. **错误语义**:映射失败/发布集校验未命中抛 `LLMUnavailableError`(M1 错误类型),上层(M3/M5)统一成用户可见文案;不把上游错误体原样下发。

## 依赖

| 模块 | 使用的接口名 | 其文档 |
|---|---|---|
| M1 llm-channel | `get_channel()`、`LLMChannel.list_models/is_available/capabilities`、`LLMUnavailableError` | `R-020/modules/llm-channel.md` |
| app/config | `settings.MODEL_CONFIG_PATH`、`MODEL_CACHE_TTL`、`HEALTH_AVAIL_TTL`、`LLM_MODEL`、`EMBEDDING_MODEL` | `backend/app/config.py` |
| utils/logger | `logger`、`log_event` | `design/modules/observability.md`(基线) |
| data/model_config.json | `llm_channel`、`llm_channel_model`(可选)、`llm_channel_capabilities`(可选)、三既有键 | `R-020/design-change.md` C7/C13 |
| M3 llm-service(消费方) | `resolve_chat_model()`返回值 | `R-020/modules/llm-service.md` |
