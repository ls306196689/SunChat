# 模块: llm-service(core/llm.py 门面:签名不变 + 通道委派 + 错误归一)

状态: draft r1 | 修订轮次: r1 | 日期: 2026-12-27 | 触发: R-020/FR-2,7,8,12 | 上级: `R-020/design-change.md` r1(M3,C5)

## 修订记录

| 版本 | 日期 | 变更 | 触发 |
|---|---|---|---|
| r1 | 2026-12-27 | 初稿 | M2 model-manager 已确认(D-020-021),Phase 5 逐模块设计第 3 个 |

## 对外接口

文件:`backend/core/llm.py`(216 行),全局单例 `ollama_service = OllamaService()`。**类名、方法名、参数签名全部不变**;返回类型仅 `chat_stream` 从 `Generator[str]` 收窄为其子类 `StreamResult`(仍可 `for chunk in …`)。

```python
# 会话别名(防环,见 D-020-019)
_http = core.channels._http          # 与 M1 共用同一个 requests.Session

class OllamaService:
    def __init__(self, api_url: str = None, model: str = None): ...
    # api_url 优先级:显式参数 → 当前通道 base_url(原 settings.LLM_API_URL 取值改为通道解析)

    def _resolve_model(self, requested=None) -> str: ...        # 委派 M2.resolve_chat_model
    def _resolve_embedding_model(self, requested=None) -> str: ...
    def list_models(self) -> List[str]: ...                     # 委派 M2
    def list_chat_models(self) -> List[str]: ...
    def list_embedding_models(self) -> List[str]: ...

    def chat(self, messages, temperature=0.7, stream=False,
             model=None, timeout=None) -> Dict: ...
    # 返回**兼容视图**(chat_service.py:541-543 的两行消费点不用改):
    # {"message":{"role":"assistant","content":<可见正文>},
    #  "model":<回显模型>, "eval_count":usage.completion_tokens,
    #  "prompt_eval_count":usage.prompt_tokens,
    #  "done": finish_reason=="stop", "finish_reason":…, "reasoning_chars":…}
    # 非 2xx → 抛 LLMError 家族;200 但可见 content 为空 → LLMEmptyContentError

    def generate(self, prompt, system="", temperature=0.7, stream=False,
                 model=None, raise_on_error=False, timeout=None): ...
    # 非流式 → str;流式 → StreamResult(Iterator[str])
    # 错误语义(见"内部关键逻辑"第 2 条):主链路与轻调用区分

    def generate_detailed(self, prompt, system="", temperature=0.7,
                          model=None, raise_on_error=True) -> Dict: ...
    # {"content":…, "tokens_used":usage.completion_tokens,
    #  "prompt_tokens":usage.prompt_tokens, "model":…}

    def chat_stream(self, messages, temperature=0.7, model=None) -> StreamResult: ...
    # StreamResult(Iterator[str]):逐块 yield 可见文本(不 yield reasoning);
    #   .meta: {"predicted_n":…, "reasoning_chars":…, "finish_reason":…,
    #           "usage":…, "elapsed_ms":…}(迭代结束后可读,供 M5 落 evt)

    def embed(self, text, model=None) -> List[float]: ...        # 不变(委派 embedding_service)
    def check_availability(self) -> bool: ...                    # 委派 M2.is_available
```

`StreamResult` 实现:`class StreamResult(Iterator[str])`,内部持有通道生成器 + `.meta` 字典,`__next__` 逐块取可见文本,迭代耗尽时把通道末态写入 `.meta`。

## 能力说明

- **提供**:
  - 对既有 8 处调用方**零签名改动**;`chat()` 的兼容视图让 `chat_service.py:541-543` 的 `raw.get("message",{}).get("content","")` 与 `raw.get("eval_count",0)` 不用改。
  - 非 2xx 统一归一成 `LLMError` 家族(带 channel/base_url/status),取代现状四处裸 `raise_for_status()`。
  - 流式末态 `.meta` 暴露 `predicted_n`/`reasoning_chars`/`finish_reason`,供 M5 落 `evt=llm.request`。
  - `max_tokens` 下限只在 compat 通道生效(M1 内部),本模块透传。
- **不提供**:
  - 不做模型名映射(交给 M2)、不做会话/落库/Agent 编排。
  - 不改 `embed()` 的嵌入通道(仍走 `EMBEDDING_API_URL`)。
  - 不引入重试/排队。

## 内部关键逻辑

1. **委派与兼容视图**:四条 LLM 出口(`chat` 70-72、`generate` 106-136、`generate_detailed` 158-173、`chat_stream` 189-191)改为"解析模型名(M2) → 取通道(M1) → 调 `chat()` → 归一结果";`chat()` 的兼容视图把 `usage.completion_tokens` 映射到既有 `eval_count` 键,`usage.prompt_tokens` 映射到 `prompt_eval_count`。
2. **错误语义(主链路 / 轻调用区分,D-020-022)**:
   - **主聊天链路**(`chat()`、`chat_stream()`、`generate_detailed(raise_on_error=True)`):非 2xx **一律抛 `LLMError` 家族**,200 空 content 抛 `LLMEmptyContentError`。`chat_service.process_message` 现有空内容守卫(`chat_service.py:544-545`)保留,路由 error 帧走 `user_message()`(C10)⇒ AC-10 的"非流式路不再静默返回 `""`"在主链路上成立。
   - **轻调用**(`generate`/`generate_detailed` 的 `raise_on_error=False` 分支,被 `memory_router.py:87`、`memory_extractor.py:61`、`search_service.py:138`、`knowledge_service.py:440` 使用):**保留"不抛异常、失败快速回退"的既有语义**(R-006),但先落 `evt=llm.failure`；非流式返回 `""`、流式 yield **`user_message()` 可读提示**而不是裸异常串 `[Error: …]`(124 行的现状被替换)。
   - `raise_on_error` 参数**保留**、语义不变(True → 抛,False → 回退),只在 False 分支补 evt 与文案改善。
3. **会话与超时**:`_http` 为 M1 的别名重导出;超时沿用 `settings.LLM_TIMEOUT=300` / `LLM_LIGHT_TIMEOUT=20`(入参 `timeout` 优先);reasoning 拉长可见首帧的预算复核留在 plan 阶段(风险表性能类)。
4. **流式末态**:`chat_stream()` 返回 `StreamResult`;迭代过程中只 yield `delta.content`;`[DONE]` 收尾后写 `.meta`;`evt=llm.request` 由 M5 在 `finalize_stream` 收尾时读 `.meta` 落盘(不在这里重复记日志)。
5. **日志**:本模块只在错误分支落 `evt=llm.failure`(kind/status/channel/base_url/summary/ms/retried=false);成功请求的 `evt=llm.request` 由 M5 收尾统一记,避免双写。

## 依赖

| 模块 | 使用的接口名 | 其文档 |
|---|---|---|
| M1 llm-channel | `get_channel()`、`LLMChannel.chat/capabilities`、`LLMError` 家族、`_http`(会话别名) | `R-020/modules/llm-channel.md` |
| M2 model-manager | `resolve_chat_model`、`resolve_embedding_model`、`get_available_models`、`is_available` | `R-020/modules/model-manager.md` |
| app/config | `settings.LLM_TIMEOUT`、`LLM_LIGHT_TIMEOUT`、`LLM_API_URL`(ollama 通道端点) | `backend/app/config.py` |
| core/embedding | `embedding_service.embed` | 基线(预流程) |
| M5 chat-service(消费方) | `chat/generate/chat_stream`返回值与 `StreamResult.meta` | `R-020/modules/chat-service.md` |
