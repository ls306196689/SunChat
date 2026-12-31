# 模块: agent-llm(Agent 路的工具调用传输)

状态: draft r1 | 修订轮次: r1 | 日期: 2026-12-27 | 触发: R-020/FR-6(兼 FR-2,12) | 上级: `R-020/design-change.md` r1(M4,C8)

## 修订记录

| 版本 | 日期 | 变更 | 触发 |
|---|---|---|---|
| r1 | 2026-12-27 | 初稿 | M3 文档完成(逐模块提问自 M3 起中止,随 design_confirmed 整体定稿),Phase 5 第 4 个 |

## 对外接口

文件:`backend/core/agent/llm.py`(71 行),全局单例 `agent_llm = AgentLLM()`。**签名与返回形状不变**。

```python
class AgentLLM:
    def __init__(self, model: str = None, temperature: float = 0.7): ...

    def _resolve_model(self) -> str: ...
    # 不变:显式 _fixed_model 优先,否则 M2.resolve_chat_model()

    def generate(self, messages: List[Dict], tools: List[Dict] = None,
                 stream: bool = False, model: Optional[str] = None) -> Dict: ...
    # 返回形状(与现状逐键一致,agent.py 的编排消费点不改):
    # {"message": {"role": "assistant", "content": <可见正文>,
    #              "tool_calls": [{"type":"function",
    #                              "function":{"name":…, "arguments":"<JSON 字符串>"},
    #                              "id": …}]        # 仅当有 tool_calls 时出现该键
    #              },
    #  "model": <回显模型或请求模型>}
    # 非 2xx → 抛 LLMError 家族(由 agent.py 既有异常路径接住);stream 参数保留现状语义

    def supports_tools(self) -> bool: ...
    # 改为:通道 capabilities().tools 优先;ollama 通道回退现有名称启发式(known 列表)
```

## 能力说明

- **提供**:
  - Agent 路在**任一通道**上的工具调用传输:`tools`/`tool_choice` 透传,`tool_calls` 解析归一到既有返回形状(FR-6)。
  - `supports_tools()` 在 compat 通道下恒为 True(能力声明),不再被模型名启发式误关。
  - 与主聊天路共享同一通道与同一套错误类型(`LLMError`),错误语义一致。
- **不提供**:
  - **不执行工具**(工具注册表与 `execute_tool` 在 `core/agent/tools.py`,编排在 `core/agent/agent.py`)。
  - 不解析 `function.arguments` 的 JSON(原样回传给编排层)。
  - 不做流式工具调用展示(现状即非流式;`stream` 参数保留但不新增语义)。
  - 不拼 URL(不再自己 `f"{settings.LLM_API_URL}/api/chat"`)。

## 内部关键逻辑

1. **走通道而非自拼请求**:现状 `generate()` 自己拼 `/api/chat` + `_http.post` + `raise_for_status()`(32-44 行);改为调 M1 `get_channel().chat(messages, tools=…, tool_choice=…, temperature=…, stream=…, model=…)` 并把 `ChannelResult` 归一成上述返回形状 —— `content` 取可见正文(reasoning 已剔除)、`tool_calls` 原样、`model` 取回显值(缺省回落请求值)。
2. **`supports_tools()` 双轨**:compat 通道 → `capabilities().tools`(恒 True,依据 A-1/E14 与 A-2/E26④ 实测 `tool_choice:"required"` 正常返回 `tool_calls`);ollama 通道 → 现有 known 列表启发式(行为不变,AC-3 回归)。**修掉的缺陷(R-12)**:compat 侧发布名是 `local`/映射名,命中不了 known 列表 ⇒ 现状必判 False ⇒ `agent.py` 的工具循环被静默关掉、Agent 路退化成纯文本。
3. **错误归一**:非 2xx 由 M1 抛 `LLMError` 家族;本模块不再捕获,交 `agent.py` 既有异常路径(与主链路一致);`evt=llm.failure` 由 M1/M3 落,本模块不重复记。
4. **`tool_choice` 透传规则**:仅当调用方传了 `tool_choice` 才进请求体(现状 `generate` 只透传 `tools`);compat 侧 `tool_choice:"required"` 实测可用,故**不额外做能力降级**;若将来上游不支持,由 `capabilities().tools=false` 在编排层降级。

## 依赖

| 模块 | 使用的接口名 | 其文档 |
|---|---|---|
| M1 llm-channel | `get_channel()`、`LLMChannel.chat`、`LLMError` 家族 | `R-020/modules/llm-channel.md` |
| M2 model-manager | `resolve_chat_model()` | `R-020/modules/model-manager.md` |
| core/agent/tools | `get_openai_tool_schemas()`(产出 `tools` 入参) | 基线(预流程 S8)+ R-001/A-1 E16 |
| app/config | `settings.LLM_TIMEOUT` | `backend/app/config.py` |
| M4 消费方 | `core/agent/agent.py`(工具循环) | 基线(预流程)+ R-002 |
