# 模块: observability-llm(横切增量:evt 新域 llm + 用户可见错误文案)

状态: draft r1 | 修订轮次: r1 | 日期: 2026-12-27 | 触发: R-020/AC-6 + 日志设计 1~6 | 上级: `design/modules/observability.md`(基线,R-013)+ `R-020/design-change.md` r1(M6,C12)

## 修订记录

| 版本 | 日期 | 变更 | 触发 |
|---|---|---|---|
| r1 | 2026-12-27 | 初稿 | Phase 5 第 6 个(M5 文档完成) |

## 对外接口

**不新增模块文件**,是对基线 `observability` 的增量:域清单扩一个 `llm`,加一组字段约定与一个文案方法。

```python
# 1) evt 新域(沿用 utils/logger.log_event,签名不变)
log_event(logger, "llm", action, result, exc=False, level=None, **fields)
#   action ∈ {channel, request, failure, capability, catalog}
#   result ∈ {ok, fail, skip}

# 2) 用户可见文案(类型化错误 → 一句话)
class LLMError:                       # 定义在 M1 core/channels/base.py
    def user_message(self) -> str: ...

# 3) 路由下发(键名与帧形状不变)
routes/chat.py:543  yield _sse({"type": "error", "error": e.user_message(), "done": True})
```

### 五动作字段表(AC-6 的机械落点)

| 动作 | 时机 | 必含字段 |
|---|---|---|
| `evt=llm.channel` | 进程启动 + 每次现读发现**生效值变化或回退** | `channel` `base_url` `model` `source(model_config\|env\|default)` `fallback(bool)` |
| `evt=llm.request` | 每次 LLM 请求结束(成功,由 M5 `finalize_stream`/`process_message` 收尾) | `trace_id` `channel` `model_req` `model_echo` `stream` `max_tokens_sent` `ttfb_ms` `ms` `finish_reason` `usage_prompt` `usage_completion` `predicted_n` `reasoning_chars` |
| `evt=llm.failure` | 五类降级/失败 | `kind(unreachable\|not_found\|model_unavailable\|busy\|empty_content\|capability)` `channel` `base_url` `status` `summary` `ms` `retried` |
| `evt=llm.capability` | 能力门禁拦截 | `req_type(chat_image\|video\|pose_report\|embedding)` `channel` `missing(vision\|tools\|embeddings)` `hint_key` |
| `evt=llm.catalog` | 清单/探活探测 | `channel` `path` `count` `ms`;失败加 `status` `body_summary` |

## 能力说明

- **提供**:
  - 事后能从日志断定"当时到底打的哪个端点、哪个通道、什么模型、发了多少 `max_tokens`、为什么失败"(AC-6 + 日志设计第 1~5 条)。
  - 用户可见错误从裸异常串(`str(e)` / `[Error: …]`)变成**一句含通道名 + 我方端点 + 原因**的文案,且**帧形状不变**。
  - reasoning 吞掉可见答案的比例可量化(`reasoning_chars` 与 `predicted_n`/`usage_completion` 对照,对应 A-2/C9)。
- **不提供**:
  - 不记消息正文、图片数据、密钥值(密钥只记 `api_key=yes|no`)。
  - 不做前端展示(无折叠面板、无诊断页改动)。
  - 不改 `utils/logger.py` 的既有机制(轮转、trace、聚合、`evt=` 永不聚合)。

## 内部关键逻辑

1. **归因规则(AC-4/日志设计第 1 条的硬约束)**:`channel` 与 `base_url` 一律取**我方适配层实际发起的值**;上游响应头 `Server: local-llm-gateway/1.0`、响应体里任何 `service:` 标注**都不采信**(A-2/C10:后者经复测未在一手响应体中出现,已降级为假设;照抄上游标注会把排障带到用户不认识的端口)。
2. **降噪**:
   - `llm.channel` 只在**值变化/回退**时记一条(每请求都记会淹掉日志);
   - 探活沿用 M2 的边沿翻转才 info(R-006/R-013);
   - `delta`/`meta` 帧零日志;
   - `evt=` 行永不参与 `AggregatingFilter` 聚合(基线约定);自由文案告警仍走 N=20 阈值聚合。
3. **文案模板**(五类 + 门禁,均含通道名与我方端点):
   | kind | 文案要点 |
   |---|---|
   | `unreachable` | 连不上 + 端点(例:通道 `openai_compatible`(`http://localhost:11435`)连不上,请检查 local-llm-manager 是否在跑) |
   | `not_found` | 路径不存在 + 端点 + 路径(例:该端点没有 `/v1/chat/completions`,可能是 Ollama 实例指向了兼容通道) |
   | `model_unavailable` | 模型未加载/名称不通 + 请求模型名 + 发布集(例:模型 `X` 未发布,当前发布 `local`) |
   | `busy` | 429 繁忙 + 可稍后重试(例:模型正忙(llama-server slot 占满),请稍后重试) |
   | `empty_content` | 200 但可见回答为空 + `max_tokens_sent` 与 `predicted_n`/`reasoning_chars`(提示可能是 reasoning 吞掉) |
   | `capability` | 缺哪项能力 + 需要怎样的实例(例:当前通道不支持图片输入,需要带 mmproj 的实例) |
4. **接线点清单**:M1(通道选择与错误归类)、M2(catalog 探测)、M3(轻调用失败分支)、M5(成功请求收尾)、M4(不重复记,交 M1/M3)。路由层只在 error 帧改文案来源,不新增 evt 域(`chat.stream` 的 done/fail 保持 R-013 现状)。
5. **敏感约束**:日志不记正文与图片;`summary` 只取错误体摘要并沿用 `log_event` 的字段净化(竖线/换行、≤120 字符);鉴权头若将来出现,只记 `api_key=yes|no`。

## 依赖

| 模块 | 使用的接口名 | 其文档 |
|---|---|---|
| utils/logger(基线 observability) | `log_event`、`logger`、`AggregatingFilter`(永不聚合 `evt=`) | `design/modules/observability.md` |
| M1 llm-channel | `LLMError.user_message()`、错误字段(channel/base_url/status/summary/elapsed_ms) | `R-020/modules/llm-channel.md` |
| M5 chat-service | `StreamResult.meta`(request 收尾字段来源) | `R-020/modules/chat-service.md` |
| 路由 | `routes/chat.py` 的 error 帧(`type`/`error`/`done` 键不变) | `R-020/design-change.md` C10 |
