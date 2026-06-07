# Agent Skill 有效输入输出设计框架

> 本文档系统定义了构建一个高可用性 Agent Skill 所需的最小输入集合和输出集合。核心结论：**输入 = 触发信号 + 任务描述 + 工具定义 + 领域知识 + 测试用例 + 用户反馈；输出 = 交付物 + 推理链 + 验证结果 + 置信度 + 遥测数据**。缺掉任何一个，Skill 要么"不知道怎么被唤醒"、要么"不知道怎么做"、要么"做完了没人知道好不好"、要么"坏了没法修"。

---

## 一、输入：一个 Skill 需要从"外界"获取什么

### 输入 1：意愿输入（Intent / Trigger Signal）

Skill 的"启动条件"，决定 Agent 什么时候调用它。

| 子项 | 说明 |
|------|------|
| **触发短语集合** | 自然语言中哪些表述应该唤醒该 Skill |
| **上下文信号** | 当前对话/文件/项目状态中隐含的触发条件 |
| **歧义消解规则** | 当多个 Skill 可能同时触发时，优先级如何判断 |

**量化标准：** 触发准确率（should-trigger / should-not-trigger 的 F1 分数）。

**设计原则：**
- description 要"推着" Agent 用，不能写得太保守——Agent 倾向于"欠触发"（undertrigger）
- 用第三人称写，同时包含 WHAT（做什么）和 WHEN（什么时候做）
- 包含具体的触发关键词和场景描述

---

### 输入 2：问题输入（Task Definition）

用户的具体任务描述。这是 Agent 的"原材料"。

```yaml
task_input:
  required:
    - user_query: "用户的自然语言指令"
    - context_files: "可选，相关文件路径列表"
  optional:
    - output_format_preference: "用户偏好的输出格式"
    - constraints: "显式约束（时间、深度、范围等）"
```

**关键设计原则：** 即使输入模糊，Skill 也必须能执行"冷启动规划"——不依赖完美输入就能开始工作。Agent 应先分析问题类型，列出需要的信息维度，再开始检索，而不是在信息不足时猜测答案。

---

### 输入 3：工具接口输入（Tool Schemas & Capabilities）

Skill 运行时可以调用的外部能力。

```yaml
tool_input:
  categories:
    - information_retrieval: "搜索 / 抓取 / 文档解析"
    - code_execution: "沙箱执行 Python/Shell"
    - file_management: "上传/下载/读写"
    - multimodal_processing: "图像理解 / 音频转录 / PDF提取（可选）"
  per_tool:
    - schema: "工具名、参数类型、必填项、返回值格式——必须精确、结构化、无歧义"
    - fallback: "每个工具的主/备策略（不要假设工具总是可用）"
    - limits: "超时、输出截断阈值、结果数量上限"
```

**关键设计原则：**
- 工具描述格式推荐 XML-wrapped JSON，统一解析、兼容性好
- 工具调用的低级错误（幻觉工具名、参数不匹配）应该在框架层拦截纠正，不给 Agent 增加认知负担
- 搜索 + 抓取 + 代码执行是最小可行工具集
- 用轻量模型对长文本做摘要后再传递给主模型，是高效的上下文管理手段

---

### 输入 4：知识输入（Domain Knowledge / Reference）

Agent 本身不具备的领域专业知识。

```yaml
knowledge_input:
  progressive_disclosure:
    level_1: "SKILL.md 内嵌的核心规则（始终在上下文中，<500 行）"
    level_2: "按需读取的 reference 文件（触发特定条件时加载）"
    level_3: "可执行的 scripts（不被加载到上下文，直接运行，节省 token）"
  formats:
    - few_shot_examples: "正例 + 反例的对比（好的做法 vs 不好的做法）"
    - golden_trajectory: "完整的专家执行轨迹（Thought → Action → Observation 三元组）"
    - patterns: "可复用的工作流模板（含决策分支）"
  principles:
    - "只写入 Agent 不知道的内容——Agent 本身已经很聪明"
    - "用「解释为什么」替代「强制 MUST」"
    - "保持术语一致性"
```

---

### 输入 5：评估输入（Test Cases & Benchmarks）

Skill 的质量不是"感觉"出来的，是测出来的。

```json
{
  "skill_name": "example-skill",
  "evals": [
    {
      "id": 1,
      "prompt": "真实的用户任务描述（不是抽象的，而是具象的、有上下文细节的）",
      "expected_output": "期望的输出描述",
      "assertions": [
        {"text": "输出包含来源引用", "passed": false, "evidence": ""},
        {"text": "答案覆盖所有子问题", "passed": false, "evidence": ""}
      ],
      "should_trigger": true,
      "files": []
    }
  ]
}
```

**评估输入的三个维度：**

| 维度 | 检查内容 |
|------|----------|
| **功能正确性** | 输出是否符合预期（通过断言验证） |
| **触发准确性** | 该触发时触发，不该触发时不触发（should-trigger / should-not-trigger） |
| **边界鲁棒性** | 异常输入下的降级行为（模糊查询、超长输出、工具不可用） |

**设计原则：**
- 测试用例必须是真实用户会说出来的话，而不是抽象的"帮我格式化数据"
- should-not-trigger 用例尤其重要——需要是"近失弹"（near-miss），即共享关键词但不该触发此 Skill
- 每个 Skill 应自带评估用例，不是一个模糊的"感觉好用"

---

### 输入 6：反馈输入（Human Review Feedback）

来自人类用户的迭代反馈，这是 Skill 改进的核心驱动。

```json
{
  "reviews": [
    {
      "run_id": "eval-0-with_skill",
      "feedback": "第三个结论的证据链断裂，需要补充引用",
      "timestamp": "2026-06-04T21:00:00Z"
    }
  ],
  "status": "complete"
}
```

**设计原则：**
- 记录失败案例比记录成功案例更重要——失败案例是改进的直接输入
- 反馈应该泛化——不能只针对这 2-3 个测试用例微调，要让 Skill 在百万次调用中都有效
- 如果所有测试用例中 Agent 都不约而同写了同样的 helper 脚本，说明这个脚本应该打包进 Skill

---

## 二、输出：一个 Skill 应该向外"交付"什么

### 输出 1：交付物输出（Deliverable Artifact）

这是用户真正关心的东西——Skill 存在的意义。

| 输出类型 | 示例 | 质量要求 |
|----------|------|----------|
| **结构化报告** | Markdown 文档、JSON 数据 | 模板一致性、字段完整性 |
| **代码/文件** | 生成的脚本、转换后的文档 | 可执行性、格式正确性 |
| **决策/建议** | 推荐方案、风险评估 | 可追溯性、置信度标注 |
| **可视化** | 图表、Canvas | 数据准确性、可读性 |

**关键设计原则：** 输出格式应该在 Skill 中显式定义模板，而不是让 Agent 自由发挥。使用 `ALWAYS use this exact template` 模式。

---

### 输出 2：推理轨迹输出（Reasoning Trace）

Agent 的"内心独白"——每一步想了什么、做了什么、观察到了什么。

```yaml
reasoning_trace:
  structure: "序列化的 (Thought, Action, Observation) 三元组"
  retention:
    thoughts_and_actions: "全部保留——Agent 需要回溯早期的决策逻辑"
    tool_observations: "只保留最近 K 个（默认 K=5）——早期观察已融入推理链，保留原始输出收益递减"
  metadata_per_step:
    - step_number: "步骤序号"
    - duration_ms: "本步耗时"
    - decision_rationale: "决策理由（为什么选择这个工具和这些参数）"
    - confidence: "本步置信度（可选）"
```

**上下文管理策略（来自 MiroThinker 的 Recency-Based Retention）：**

| 信息类型 | 保留策略 | 理由 |
|----------|----------|------|
| 思考和行动链 | **全部保留** | Agent 需要回溯早期的决策逻辑 |
| 工具观察结果 | **只保留最近 K 个** | 早期观察已融入推理，继续保留收益低但成本高 |
| 超过 K 的观察 | **丢弃** | 实验证明几乎无性能损失，但释放大量上下文空间 |
| 单次超长输出 | **截断至 L tokens + 标记 [truncated]** | 防止单次输出耗尽上下文 |

---

### 输出 3：验证输出（Verification Signals）

不是事后检查，而是嵌入在推理过程中的持续质量信号。

| 验证层级 | 时机 | 输出选项 | 频率 |
|----------|------|----------|------|
| **局部验证** | 每步执行后 | PASS / REFINE（修正）/ RECONSIDER（回退）/ RESTART（重启） | 高 |
| **全局验证** | 最终答案生成前 | ACCEPT（接受）/ SUPPLEMENT（补充）/ REGENERATE（重新生成） | 低 |
| **工具校正** | 工具调用出错时 | 自动修正后的调用（静默修正，不给 Agent 增加认知负担） | 按需 |

**局部验证检查项：**
```yaml
local_checks:
  - planning_quality: "搜索策略是否覆盖了所有必要信息维度？"
  - tool_call_validity: "工具名是否在已注册列表中？参数是否合法？"
  - reasoning_consistency: "当前推理是否与之前的推理矛盾？"
  - hypothesis_soundness: "新假设是否与所有已有证据一致？"
```

**全局验证检查项：**
```yaml
global_checks:
  - evidence_chain_completeness: "每个关键结论是否都有明确的来源支撑？"
  - logical_coherence: "推理过程是否存在断裂或跳跃？"
  - source_credibility: "引用的来源是否可靠（权威性、时效性、一致性）？"
  - completeness: "是否覆盖了问题的所有维度？"
```

**设计原则：**
- 局部验证用小 prompt（低成本高频），全局验证用大 prompt（高成本低频）
- 验证失败必须有明确的后续行动，不能只是标记
- 对于高风险场景（金融、医疗、法律），建议使用外部验证模型

---

### 输出 4：置信度输出（Confidence & Uncertainty）

区分"确定知道"和"推测判断"。这是 Agent 诚实性的核心指标。

```yaml
confidence_levels:
  confirmed:
    label: "✅ 确定结论"
    requirement: "附带精确来源引用（URL / 文档名 / 行号）"
    example: "根据来源[3]的数据，2024年Q4营收为12.3亿美元"
  
  speculative:
    label: "⚠️ 推测结论"
    requirement: "明确标注推测依据和替代可能"
    example: "基于当前已知的前三项数据推测，整体趋势可能是……但需要确认第四项数据后才有确定性结论"
  
  unknown:
    label: "❓ 无法判断"
    requirement: "说明缺失了什么信息，建议如何获取"
    example: "关于[子问题X]，当前检索未能获取到直接证据。建议：1. 搜索[具体关键词]；2. 查阅[具体数据源]"
  
  quantitative:
    label: "📊 量化置信度"
    requirement: "如果任务适用（如预测、分类），给出数值置信度"
    example: "综合以上证据，答案置信度约为 85%（不确定度主要来源于[具体原因]）"
```

**设计原则：**
- 每个关键陈述必须附带来源引用
- 区分确定性结论和推测性结论
- 如果信息不足以给出确定答案，明确说明不确定度
- 禁止在信息不足时编造答案

---

### 输出 5：遥测输出（Telemetry & Logging）

用于监控、调试、迭代的运营数据。没有遥测的 Skill 是"黑箱"——坏了不知道怎么坏的，好了不知道为什么好的。

```yaml
telemetry:
  per_invocation:
    - total_duration_ms: "总耗时"
    - total_tokens: "token 消耗"
    - steps_count: "推理步数"
    - tools_called: "工具调用次数及成功/失败统计"
    - episode_restarts: "Clean-Slate 重启次数及触发原因"
    - context_size_at_end: "最终上下文大小"
    - failure_mode: "如果失败，失败分类和根因"
  
  failure_categories:
    - tool_failure: "工具不可用或返回错误"
    - retrieval_insufficient: "未能获取到关键信息"
    - reasoning_error: "逻辑推导有误"
    - format_error: "答案格式不符合要求"
    - timeout: "达到最大轮次未完成"
  
  aggregation:
    - pass_rate: "评估通过率（Pass@1 Avg@N）"
    - avg_duration: "平均耗时"
    - avg_tokens: "平均 token 消耗"
    - common_failures: "高频失败模式排行"
    - regression_flags: "性能下降预警"
```

**设计原则：**
- 每个 Skill 应输出结构化日志
- 失败案例分类比成功统计更重要
- 评估应覆盖正常路径和异常路径
- 用 `Pass@1 (Avg@N)` 同时反映最大潜力和稳定性

---

## 三、完整的 I/O 心智模型

```
                    ┌─────────────────────────────────────────────────┐
                    │                 SKILL 运行时                      │
                    │                                                  │
  ① 意愿输入 ─────→│  ┌─ 触发决策（description 匹配）                  │
  ② 问题输入 ─────→│  ├─ 冷启动规划（分析问题类型 + 信息维度）          │
  ③ 工具输入 ─────→│  ├─ ReAct 循环                                    │──→ ① 交付物输出
  ④ 知识输入 ─────→│  │   Think → Act → Observe → Verify → Filter     │──→ ② 推理轨迹输出
  ⑤ 评估输入 ─────→│  ├─ 双层验证（局部 + 全局）                       │──→ ③ 验证输出
  ⑥ 反馈输入 ─────→│  └─ Clean-Slate 重启（质量劣化时）                │──→ ④ 置信度输出
                    │                                                  │──→ ⑤ 遥测输出
                    └─────────────────────────────────────────────────┘
                              ↑                           │
                              │       迭代改进             │
                              └───────────────────────────┘
```

### 数据流方向说明

```
输入方向（外界 → Skill）：
  评估输入（测试用例）用于 Skill 开发阶段，不进入运行时
  反馈输入用于 Skill 迭代阶段，不进入单次运行时
  其余四项在每次调用时都被消费

输出方向（Skill → 外界）：
  交付物 → 用户
  置信度 → 用户
  推理轨迹 → 开发者 / 调试
  验证输出 → 决策（修正/回退/重启）
  遥测数据 → 监控 / 评估 / 迭代
```

---

## 四、有效性衡量公式

一个 Skill 的可用性 ≈ 输入质量 × 输出可靠性 × 迭代速度。

| 维度 | 衡量指标 | 关键输入 | 关键输出 |
|------|----------|----------|----------|
| **触发可用性** | 是否在需要时被正确唤醒 | ① 意愿输入 | — |
| **执行可靠性** | 是否能稳定完成任务 | ③ 工具输入 | ② 推理轨迹 + ③ 验证输出 |
| **输出质量** | 输出是否满足用户期望 | ② 问题输入 + ④ 知识输入 | ① 交付物 + ④ 置信度 |
| **可迭代性** | 能否基于反馈持续改进 | ⑤ 评估输入 + ⑥ 反馈输入 | ⑤ 遥测数据 |
| **资源效率** | token/时间的性价比 | ③ 工具输入的 fallback 配置 | ⑤ 遥测中的 token/time 指标 |

---

## 五、速查清单

构建一个 Agent Skill 时，按以下清单逐一确认：

### 输入侧
- [ ] 意愿输入：description 是否包含具体的触发词和场景？是否用第三人称？
- [ ] 问题输入：是否支持冷启动规划（即使输入模糊也能开始）？
- [ ] 工具输入：每个工具是否有精确的 schema？是否有 fallback？
- [ ] 知识输入：是否只写 Agent 不知道的内容？是否用"解释为什么"替代"强制 MUST"？
- [ ] 评估输入：是否有 2-3 个真实测试用例？是否有 should-not-trigger 的边界用例？
- [ ] 反馈输入：是否设计了收集和分析失败案例的流程？

### 输出侧
- [ ] 交付物：是否有显式的输出模板？是否要求附带来源引用？
- [ ] 推理轨迹：是否区分了"必须保留"和"可以丢弃"的信息？
- [ ] 验证输出：关键决策点是否有验证步骤？验证失败是否有明确的后续行动？
- [ ] 置信度：是否区分了确定结论和推测结论？
- [ ] 遥测数据：是否输出结构化日志？是否对失败模式做了分类？

---

## 六、关键设计原则速记

| # | 原则 | 一句话 |
|---|------|--------|
| 1 | **有效交互** | 提升每一步质量比增加步数更重要 |
| 2 | **近因优先** | 最近 5 个观察决定下一步，更早的可以丢弃 |
| 3 | **Clean-Slate** | 陷入死循环时，丢弃一切重新开始——不要在混乱的上下文中修复 |
| 4 | **框架容错** | 工具调用的低级错误在框架层修正，不给模型增加认知负担 |
| 5 | **验证内嵌** | 每一步都验证，而不是最后才检查 |
| 6 | **难度分层** | 简单事简单做（精简 prompt），难事用更多资源和验证 |
| 7 | **渐进披露** | SKILL.md 写核心规则，详细内容放到按需读取的 reference 文件 |
| 8 | **泛化优于拟合** | Skill 要为百万次调用设计，不能只对这 2-3 个测试用例有效 |
| 9 | **为什么优于必须** | 解释推理逻辑比强制规则更有效 |
| 10 | **诚实优于完美** | 宁愿标注"我不知道"，也不编造答案 |

---

*文档创建于 2026-06-04 | 基于 MiroThinker 设计哲学 + Cursor Skill 创建规范 + Claude Code Skill 开发指南*
