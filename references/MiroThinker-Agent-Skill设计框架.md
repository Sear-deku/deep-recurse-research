# MiroThinker Agent Skill 通用设计框架

> 本文档基于 MiroThinker 项目的设计哲学，提炼出一套通用的 Agent Skill 设计方法论。文档面向 LLM（大语言模型）阅读和学习，旨在作为构建复杂研究型 Agent 时的设计参考和 Skill 开发指南。

---

## 一、MiroThinker 项目概述

MiroThinker 是由 MiroMind 团队开发的**开源深度研究 Agent**，在 BrowseComp（88.2）、BrowseComp-ZH（84.4）等复杂推理基准上达到世界领先水平。其核心定位是让开源模型在长链推理（long-horizon reasoning）任务上匹敌甚至超越闭源商业系统。

项目代码仓库：https://github.com/MiroMindAI/MiroThinker

**关键版本演进：**

| 版本 | 核心贡献 |
|------|----------|
| v0.1-v0.2 | ReAct 范式 + SFT/DPO 训练，建立基础 Agent 能力 |
| v1.0 | 提出 Interactive Scaling（第三维扩展），256K 上下文 + 600 次工具调用 |
| v1.5 | 金融预测优化，Recency 上下文管理成熟化 |
| v1.7 | Agentic Mid-training 强化原子能力，更少的轮次解决更复杂的问题 |
| H1 | **双层验证机制**（局部 + 全局），推理过程中嵌入验证 |

---

## 二、MiroThinker 的七条核心设计哲学

这些设计哲学是整个框架的基础。在构建任何 Agent Skill 时，应始终回归这些原则。

### 哲学 1：有效交互扩展 > 单纯增加交互步数

**核心论点：** 更长的推理链不一定更好。如果每一步的推理质量差，更多交互只会积累噪声和传播错误。因此，**提升每一步的可靠性比增加步数更重要**。

**在 MiroThinker 中的实现：**
- 通过 Agentic Mid-training 预先强化模型的规划、推理、工具使用、总结等原子能力
- v1.7 相比 v1.5 用更少的推理轮次解决了更复杂的任务
- 双层验证机制确保每一步和整条链的质量

**Skill 设计启示：** 在 Skill 中，优先保证单步质量（prompt 精准、tool schema 清晰、fallback 完善），再考虑增加交互深度。

### 哲学 2：近因优先（Recency Bias）

**核心论点：** Agent 的后续决策**主要依赖最近的观察结果**，而非遥远的早期输出。保留全部思维链，但只保留最近的 K 个工具观察，是一种极高性价比的上下文利用策略。

**在 MiroThinker 中的实现：**
- 只保留最近 K=5 个工具观察结果
- **完整保留**全部的思考（Thought）和行动（Action）轨迹
- 超出窗口的早期工具输出直接丢弃
- 实验证明：此策略几乎无性能损失，但释放了大量上下文空间

**Skill 设计启示：** 在长链 Skill 中，将上下文管理作为首要设计考虑。区分「必须保留的推理链」和「可以丢弃的历史观察」。

### 哲学 3：Clean-Slate 重启（Clean-Slate Restart）

**核心论点：** 当 Agent 陷入死循环或上下文劣化时，**不要试图在混乱的上下文中修复**，而是直接丢弃全部状态、从原始查询重新开始。

**在 MiroThinker 中的实现：**
- 外层 Episode Loop：当达到最大轮次或格式持续错误时触发重启
- 新 Episode 从零开始：`C₀⁽ᵉ⁾ = {q}`
- 最后一个 Episode 强制产出答案 + 回溯最佳中间答案

**Skill 设计启示：** 在 Skill 中设计「逃生舱」机制——当检测到上下文质量下降到阈值以下时，触发重置或状态压缩。

### 哲学 4：框架层容错 > 模型层容错

**核心论点：** 语言模型天然会犯低级错误（幻觉工具名、参数不匹配等）。**在框架层面自动拦截和纠正这些错误**，比训练模型不犯错更高效。

**在 MiroThinker 中的实现：**
- 拦截格式错误的工具调用（错误的 server routing、幻觉的工具名、不匹配的参数名）
- 在框架层自动纠正后再执行
- 避免在长链推理中因累积的微小错误而整体失败

**Skill 设计启示：** 在 Skill 的执行环境中，为工具调用层添加「前置校验器」——输入格式检查、schema 验证、自动纠正。

### 哲学 5：验证内嵌于推理

**核心论点：** 验证不是事后检查，而是推理过程的有机组成部分。每一步和整条链都应该被持续验证。

**在 MiroThinker 中的实现（H1）：**
- **局部验证**：每一步的规划决策、工具调用、假设更新都被评估和精炼
- **全局验证**：审计整个推理轨迹，比较候选解路径，选最优的
- 验证在推理过程中运行，而非生成完成后

**Skill 设计启示：** 在 Skill 中嵌入「自我审视」步骤——在关键决策点暂停并反思。对于多路径任务，生成多个候选解然后比较。

### 哲学 6：双源数据 + 难度自适应训练

**核心论点：** 训练数据需要同时兼顾 **数量（覆盖广度）** 和 **质量（推理深度）**，并且按照难度分配给不同训练阶段。

**在 MiroThinker 中的实现：**
- **Corpus Pipeline**：从文档知识图谱大规模合成多跳 QA（高吞吐量，广覆盖）
- **WebHop Pipeline**：基于网页搜索构建精确推理树（高质量，可控难度）
- **Difficulty-Adaptive Filtering**：简单题 → SFT，中等题 → DPO，难题 → GRPO(RL)

**Skill 设计启示：** 在 Skill 的 prompt 和数据流程中，识别任务的难度层次，对不同难度的子任务使用不同的处理策略。

### 哲学 7：信息泄漏主动拦截

**核心论点：** 在研究型任务中，训练数据可能意外包含测试集答案。必须在基础设施层面主动监控和拦截。

**在 MiroThinker 中的实现：**
- 在工具层封禁 HuggingFace 等已知泄漏源
- 动态更新封禁列表
- Canary string 测试

**Skill 设计启示：** 如果 Skill 涉及数据构造或评估，明确标注数据隔离策略。

---

## 三、通用 Agent Skill 设计框架

基于上述哲学，以下是 Agent Skill 的六层架构设计框架。每一层对应 Skill 开发中的一个关注维度。

### 框架总览

```
┌──────────────────────────────────────────────────────┐
│                  第 6 层：质量保障层                    │
│              (评估、监控、污染防护、迭代)                │
├──────────────────────────────────────────────────────┤
│                  第 5 层：训练策略层                    │
│         (Mid-training → SFT → DPO → RL)               │
├──────────────────────────────────────────────────────┤
│                  第 4 层：验证层                        │
│            (局部验证 + 全局验证 + 工具校正)              │
├──────────────────────────────────────────────────────┤
│                  第 3 层：交互循环层                     │
│         (Dual-Loop + ReAct + 上下文管理)               │
├──────────────────────────────────────────────────────┤
│                  第 2 层：工具接口层                     │
│       (信息检索 / 代码执行 / 文件传输 / MCP)            │
├──────────────────────────────────────────────────────┤
│                  第 1 层：原子能力层                     │
│     (Planning / Reasoning / Tool-Use / Summarization) │
└──────────────────────────────────────────────────────┘
```

**层级关系说明：** 下层为上层提供基础能力。第 1 层定义了 Agent 能「做什么」的基本单元；第 2-3 层定义了「怎么做」的执行框架；第 4 层确保「做得对」；第 5-6 层确保「越来越好」。

---

### 第 1 层：原子能力层（Atomic Skills）

**定位：** Agent 能力的最小可训练单元。这些能力应该在 Skill 的 prompt 和训练数据中被显式建模和强化。

```yaml
atomic_skills:
  # ──────────────────────────────────────────────
  # 能力 1: 冷启动规划 (Cold-Start Planning)
  # ──────────────────────────────────────────────
  planning:
    summary: "仅根据用户原始查询，生成结构化执行计划和首次工具调用"
    input: "user_query_only"
    output: "structured_plan + first_tool_call"
    
    quality_criteria:
      - label: "不过度约束搜索范围"
        bad: "搜索'2025年诺贝尔物理学奖获得者阿兰·阿斯佩的出生地'"
        good: "先搜索诺贝尔物理学奖2025年获得者名单，再逐一查询出生地"
      - label: "不提前猜测答案实体"
        bad: "直接假设答案为巴黎"
        good: "先检索信息，再根据证据得出结论"
      - label: "不直接复制查询原文作为搜索词"
        bad: "搜索完全相同的用户查询文本"
        good: "将查询拆解为关键词组合搜索"
      - label: "确保计划覆盖所有必要信息维度"
        bad: "仅搜索单一维度信息"
        good: "列出需要获取的所有信息维度，逐一规划检索策略"
    
    filtering_pipeline:
      step_1: "分类器：将问题归类为逻辑/数学、谜题型多跳检索、直接检索等"
      step_2: "类别特定标准过滤：每个类别有独立的拒绝标准"
      step_3: "K次重采样：不通过则重新生成，最多K次"
      step_4: "全部丢弃：K次都失败则丢弃该样本"
    
    skill_prompt_design:
      principles:
        - "要求 Agent 先分析问题类型"
        - "要求 Agent 列出需要的信息维度"
        - "要求 Agent 为每个维度设计检索策略"
        - "禁止在规划阶段输出最终答案"

  # ──────────────────────────────────────────────
  # 能力 2: 上下文推理 (Context-Conditioned Reasoning)
  # ──────────────────────────────────────────────
  reasoning:
    summary: "基于已有对话历史、工具调用记录和观察结果，进行证据整合和下一步决策"
    input: "full_context (dialogue_history + previous_tool_calls + observations)"
    output: "reasoning_step + next_action_decision"
    
    sub_skills:
      evidence_consolidation:
        description: "将来自多个来源的信息整合为一致的认知"
        pattern: "来源A说X，来源B说Y，交叉验证发现……因此综合判断为Z"
      
      tool_use_decision:
        description: "基于当前认知决定下一步应该调用哪个工具和什么参数"
        pattern: "当前已知信息不足以回答，我缺少关于……的信息，因此需要调用……"
      
      hypothesis_update:
        description: "根据新获取的证据更新或修正之前的假设"
        pattern: "之前的假设是……，但新证据表明……，因此修正为……"
    
    skill_prompt_design:
      principles:
        - "要求 Agent 引用具体来源编号或URL"
        - "区分'已知事实'和'推断结论'"
        - "当证据矛盾时，要求显式标注并解释取舍"

  # ──────────────────────────────────────────────
  # 能力 3: 工具执行 (Tool Execution)
  # ──────────────────────────────────────────────
  tool_execution:
    summary: "正确构造工具调用、执行工具、处理返回结果和错误"
    
    sub_skills:
      function_calling:
        description: "按照预定义的函数接口构造合法的工具调用"
        requirements:
          - "工具名必须精确匹配已注册的工具"
          - "参数类型和必填字段必须正确"
          - "参数值必须在合法范围内"
      
      mcp_integration:
        description: "通过 Model Context Protocol 与外部工具服务交互"
        requirements:
          - "理解 MCP 的 server/tool 两层路由"
          - "能处理动态工具发现"
          - "支持多 MCP server 同时连接"
      
      error_recovery:
        description: "工具调用失败后的自动恢复策略"
        strategies:
          - retry: "相同参数重试（适用于临时性错误）"
          - reformat: "修正参数格式后重试"
          - fallback: "切换到备用工具或备用参数"
          - escalate: "无法自动恢复时通知上层决策"
      
      output_processing:
        description: "处理工具返回结果，提取关键信息"
        strategies:
          - truncation: "超长结果截断并标记 [Result truncated]"
          - summarization: "用小模型对长文本做摘要后再传递给主模型"
          - filtering: "从结构化结果中只提取相关字段"

  # ──────────────────────────────────────────────
  # 能力 4: 总结与答案生成 (Summarization & Answer Generation)
  # ──────────────────────────────────────────────
  summarization:
    summary: "将分散的观察结果聚合为结构化的中间总结或最终答案"
    
    sub_skills:
      intermediate_summary:
        description: "推理过程中的阶段性汇总"
        purpose: "压缩已有信息，释放上下文空间，辅助下一步决策"
        format: "当前已知：1. ... 2. ...  尚需确认：...  下一步计划：..."
      
      final_answer:
        description: "最终答案生成"
        requirements:
          - "每个关键陈述必须附带来源引用"
          - "区分确定性结论和推测性结论"
          - "如果信息不足以给出确定答案，明确说明不确定度"
          - "标注答案的置信度级别"
```

**Skill 设计要点（第 1 层）：**
- 每个原子能力对应一段独立的 prompt 模板
- 原子能力之间通过明确的输入/输出接口连接
- 质量标准和过滤规则要作为 prompt 的一部分内嵌

---

### 第 2 层：工具接口层（Tool Interface）

**定位：** 定义 Agent 与外部世界交互的标准化接口。工具的组织、描述格式、调用协议都在这一层约定。

```yaml
tool_interface:
  # ──────────────────────────────────────────────
  # 工具分类体系
  # ──────────────────────────────────────────────
  categories:
    information_retrieval:
      description: "从外部信息源获取知识"
      tools:
        search:
          name: "search_tool"
          description: "向搜索引擎提交查询，返回排序结果"
          backend: "可配置（Google/Serper/Bing/自建）"
          output_schema:
            - field: "title"
              description: "结果标题"
            - field: "url"
              description: "结果链接"
            - field: "snippet"
              description: "结果摘要"
          configurable_params:
            - "结果数量上限"
            - "搜索地域/语言偏好"
        
        scrape:
          name: "scrape_tool"
          description: "从指定 URL 提取和摘要内容"
          pipeline:
            primary: "主抓取后端"
            fallback: "备用抓取后端（多级回退）"
          post_processing:
            method: "LLM-based summarization"
            purpose: "将原始网页内容压缩为任务相关的精简证据"
            model: "轻量级模型即可，对整体性能影响小"
          quality_attributes:
            - "多级回退保证可靠性"
            - "LLM摘要避免原始长文本占据上下文"
            - "任务相关性过滤"
    
    code_execution:
      description: "在隔离环境中执行代码"
      tools:
        sandbox_create:
          description: "创建隔离沙箱实例"
          backend: "E2B / Docker / 自定义沙箱"
        shell_execute:
          description: "在沙箱中执行 shell 命令"
        python_execute:
          description: "在沙箱中执行 Python 代码"
      security:
        - "网络隔离"
        - "资源限制（CPU/内存/时间）"
        - "文件系统隔离"
    
    file_management:
      description: "文件的上传、下载和传输"
      tools:
        upload_local_to_sandbox:
          description: "本地文件上传到沙箱"
        download_sandbox_to_local:
          description: "沙箱文件下载到本地"
        download_internet_to_sandbox:
          description: "从互联网URL直接下载到沙箱"
    
    multimodal_processing:
      description: "多模态信息的处理（可选）"
      tools:
        vision:
          description: "图像理解和描述"
        audio_transcription:
          description: "音频转录为文本"
        document_reading:
          description: "PDF/Word/PPT 等文档内容提取"
  
  # ──────────────────────────────────────────────
  # 工具描述格式规范
  # ──────────────────────────────────────────────
  description_format:
    recommendation: "XML-wrapped JSON"
    reason: "统一解析、兼容性好、性能最优"
    template: |
      <tool>
        <name>tool_name</name>
        <description>工具的功能描述，包括适用场景和限制</description>
        <parameters>
          <parameter name="param1" type="string" required="true">参数说明</parameter>
          <parameter name="param2" type="integer" required="false" default="10">参数说明</parameter>
        </parameters>
        <returns>返回值格式说明</returns>
        <example>使用示例</example>
      </tool>
  
  # ──────────────────────────────────────────────
  # 调用协议
  # ──────────────────────────────────────────────
  protocol:
    primary: "MCP (Model Context Protocol)"
    fallback: "Function Calling"
    comparison:
      MCP_advantages:
        - "支持动态工具发现"
        - "更自然的上下文协商"
        - "支持复杂工具组合"
        - "更接近真实的人机交互模式"
      FunctionCalling_advantages:
        - "标准化的输入输出规范"
        - "更简单的集成"
        - "更广泛的框架支持"
```

**Skill 设计要点（第 2 层）：**
- 工具描述必须精确、结构化，减少模型的解析歧义
- 核心工具（搜索 + 抓取 + 代码执行）是最小可行集
- 为每个工具设计 fallback 策略，不要假设工具总是可用
- 用轻量模型做内容摘要是一种高效的上下文管理手段

---

### 第 3 层：交互循环层（Interaction Loop）

**定位：** 定义 Agent 如何与环境和工具进行多轮交互。这是 Agent 执行流程的核心骨架。

```yaml
interaction_loop:
  # ──────────────────────────────────────────────
  # 双循环架构（Dual-Loop Architecture）
  # ──────────────────────────────────────────────
  dual_loop:
    description: "外层管理轨迹级重启，内层驱动单步推理执行"
    
    outer_episode_loop:
      purpose: "轨迹级生命周期管理"
      
      triggers:
        max_turns_exhausted:
          condition: "当前 Episode 达到预设的最大轮次数"
          action: "触发新的 Episode"
        format_error:
          condition: "答案格式持续错误，无法自动修正"
          action: "触发新的 Episode"
        quality_degradation:
          condition: "上下文质量显著下降（可选检测）"
          action: "触发新的 Episode 或上下文压缩"
      
      restart_strategy:
        name: "Clean-Slate Restart"
        description: "完全丢弃当前 Episode 的全部状态，从原始查询重新开始"
        rationale: "避免在混乱的上下文中修复，新上下文效率更高"
        implementation: "新 Episode 的初始上下文仅包含原始查询 q"
      
      final_episode_policy:
        description: "最后一个 Episode 的特殊处理"
        rules:
          - "即使达到 T_max 也不重启，强制产出答案"
          - "如果无法产出完整答案，回溯整个轨迹中质量最高的中间答案"
          - "确保 Agent 不会静默失败——始终返回其最佳可用答案"
      
      max_retries: "R_max（可配置参数）"
    
    inner_step_loop:
      paradigm: "ReAct (Reasoning + Acting)"
      
      step_sequence:
        - phase: "Think"
          action: "f_θ(q, C_t) → T_t"
          description: "基于当前上下文进行内部推理，生成思考"
        
        - phase: "Act"
          action: "π_θ(C_t, T_t) → A_t"
          description: "基于轨迹历史和当前思考，决定下一步工具调用"
        
        - phase: "Observe"
          action: "Tool(A_t) → O_t"
          description: "执行工具调用，获取环境观察结果"
        
        - phase: "Update"
          action: "H_{t+1} = H_t ∪ {(T_t, A_t, O_t)}"
          description: "将本轮的三元组追加到轨迹日志"
        
        - phase: "Filter"
          action: "C_{t+1} = Φ(H_{t+1})"
          description: "应用上下文管理策略，生成下一轮的有效上下文"
        
        - phase: "Check"
          action: "判断是否满足终止条件"
          termination_conditions:
            - "A_t = ∅（模型决定不再需要工具调用）"
            - "t >= T_max（达到最大轮次）"
            - "模型输出最终答案标记"
  
  # ──────────────────────────────────────────────
  # 上下文管理策略
  # ──────────────────────────────────────────────
  context_management:
    strategy: "Recency-Based Retention（基于近因的保留策略）"
    
    core_insight: "Agent 的后续决策主要依赖最近的观察结果，而非遥远的早期输出"
    
    retention_rules:
      thoughts_and_actions:
        policy: "ALWAYS_KEEP_ALL"
        description: "完整的思考和行动链必须永久保留"
        rationale: "保留全局推理上下文，Agent 需要回溯早期的决策逻辑"
      
      tool_observations:
        policy: "KEEP_RECENT_K"
        default_K: 5
        description: "只保留最近 K 个工具观察结果"
        rationale: "早期观察已融入推理链，保留原始输出收益递减但成本高"
        edge_case: "当 t ≤ K 时，所有观察都保留（仅受截断限制）"
    
    truncation:
      name: "Result Truncation（结果截断）"
      purpose: "防止单次工具输出超出上下文预算"
      mechanism: "每个工具输出限制为 L tokens，超出部分截断并追加 '[Result truncated]'"
      model_reaction: "标记告知模型输出不完整，模型应发出更精确的后续请求"
    
    mathematical_formulation:
      sliding_window: "S_t(K) = {i ∈ {1,...,t-1} | i ≥ t-K}"
      filtered_context: "C_t = {(T_i, A_i, Φ_t(O_i))}_{i=1}^{t-1}"
      observation_operator: |
        Φ_t(O_i) = {
          Trunc_L(O_i),  if i ∈ S_t(K)
          ∅,             otherwise
        }
    
    benefits:
      - "保留推理和行动轨迹的完整性"
      - "聚焦模型注意力于最相关的近期观察"
      - "释放上下文空间给更深的推理和更多工具使用"
      - "实验证明：几乎无性能损失"
  
  # ──────────────────────────────────────────────
  # 工具调用鲁棒性
  # ──────────────────────────────────────────────
  tool_call_robustness:
    description: "框架层自动纠正常见工具调用错误"
    level: "framework_level（框架层）"
    rationale: "不给模型增加纠错认知负担，在框架层静默修正"
    
    error_types:
      server_routing_error:
        description: "工具调用指向了不存在的 MCP server"
        correction: "根据工具名自动匹配正确的 server"
      
      hallucinated_tool_name:
        description: "模型生成了一个不在已注册工具列表中的工具名"
        correction: "通过模糊匹配找到最接近的已注册工具"
      
      parameter_mismatch:
        description: "参数名或类型不符合工具 schema"
        correction: "自动映射或填充默认值"
    
    fallback_handling:
      description: "工具执行失败后的处理链"
      chain:
        - "重试（临时性错误）"
        - "参数修正后重试"
        - "切换到备用工具"
        - "向上层报告无法处理的错误"
  
  # ──────────────────────────────────────────────
  # 关键参数
  # ──────────────────────────────────────────────
  configurable_parameters:
    K:
      name: "上下文保留预算"
      default: 5
      description: "保留最近 K 个工具观察"
      tuning_guide: "简单任务可降低 K，复杂多跳任务可适当增加"
    
    T_max:
      name: "每 Episode 最大轮次"
      description: "按任务复杂度设定，BrowseComp 类任务需要更多轮次"
      per_benchmark_tuning: true
    
    R_max:
      name: "最大 Episode 重启次数"
      description: "总的重启尝试上限"
    
    L:
      name: "单次工具输出截断长度"
      description: "防止单次输出耗尽上下文"
```

**Skill 设计要点（第 3 层）：**
- Skill 的 prompt 中应明确执行循环的终止条件
- 上下文管理是 Skill 设计的核心，而非事后优化
- 为 Skill 设计明确的「逃生舱」：预定义什么情况下应重启
- 双循环架构适用于任何需要长链推理的 Skill

---

### 第 4 层：验证层（Verification Layer）

**定位：** 确保 Agent 的输出质量和推理正确性。验证不是事后检查，而是嵌入在推理过程中。

```yaml
verification:
  # ──────────────────────────────────────────────
  # 局部验证（Step-Level）
  # ──────────────────────────────────────────────
  local_verification:
    description: "在每一步推理中嵌入验证，提前发现和纠正错误"
    scope: "per_step"
    timing: "推理过程中实时执行"
    
    verification_targets:
      planning_quality:
        description: "规划决策是否合理"
        checks:
          - "搜索策略是否覆盖了所有必要信息维度？"
          - "是否存在跳跃推理（跳过必要的中间步骤）？"
          - "工具选择是否匹配任务需求？"
      
      tool_call_validity:
        description: "工具调用是否正确"
        checks:
          - "工具名是否在已注册列表中？"
          - "参数类型和必填字段是否满足？"
          - "参数值是否在合法范围内？"
      
      reasoning_consistency:
        description: "推理步骤是否一致"
        checks:
          - "当前推理是否与之前的推理矛盾？"
          - "引用的证据是否确实支持结论？"
          - "是否有逻辑漏洞（如循环论证、错误归因）？"
      
      hypothesis_soundness:
        description: "假设更新是否合理"
        checks:
          - "新假设是否与所有已有证据一致？"
          - "是否考虑了替代假设？"
          - "更新幅度是否与证据强度匹配？"
    
    verification_actions:
      pass: "继续执行"
      refine: "修正当前步骤后继续"
      reconsider: "回到上一步，考虑替代方案"
      restart: "触发 Episode 重启"
    
    implementation_approaches:
      llm_self_check:
        description: "让同一个模型在生成后自检"
        prompt_pattern: "请检查上一步的推理和决策：1. 搜索策略是否充分？2. 工具调用是否正确？3. 结论是否有证据支撑？如有问题，请修正后重新输出。"
      
      external_verifier:
        description: "用独立的验证模型检查"
        advantage: "避免自检盲区"
        tradeoff: "额外计算开销"
  
  # ──────────────────────────────────────────────
  # 全局验证（Trajectory-Level）
  # ──────────────────────────────────────────────
  global_verification:
    description: "在生成最终答案前，审计整个推理轨迹"
    scope: "per_trajectory"
    timing: "答案生成前执行"
    
    verification_targets:
      evidence_chain_audit:
        description: "审计证据链的完整性和连贯性"
        checks:
          - "每个关键结论是否都有明确的证据来源？"
          - "证据链中是否存在断裂（结论跳过了必要的中间推理）？"
          - "来源是否可信（权威性、时效性、一致性）？"
      
      candidate_path_comparison:
        description: "如果有多个候选推理路径，进行比较选出最优"
        method: "生成多个候选答案及其推理链，评估每条链的连贯性和证据支撑质量"
        selection_criterion: "选择证据链最连贯、最扎实的路径"
      
      completeness_check:
        description: "确保答案覆盖了所有问题维度"
        checks:
          - "问题中的所有子问题是否都得到了回答？"
          - "是否存在应该搜索但未搜索的信息维度？"
          - "答案中的不确定度是否被明确标注？"
    
    verification_actions:
      accept: "答案通过验证，直接输出"
      supplement: "补充缺失证据后输出"
      regenerate: "基于审计结果重新生成答案"
  
  # ──────────────────────────────────────────────
  # 通用验证 prompt 模板
  # ──────────────────────────────────────────────
  verification_prompt_templates:
    local_step_template: |
      你正在审查 Agent 的上一步推理和行动。

      【任务】：{original_query}

      【当前步骤的推理】：{current_thought}
      【当前步骤的行动】：{current_action}
      【行动结果】：{current_observation}

      请按以下维度审视：
      1. 推理逻辑：推理是否合理？是否有逻辑漏洞？
      2. 工具使用：工具选择是否恰当？参数是否正确？
      3. 信息充分性：获取的信息是否足够推进任务？
      4. 错误检测：是否存在幻觉、错误归因或证据误读？

      如果发现问题，请输出修正后的 reasoning 和 action。
      如果没有问题，请输出 PASS。

    global_trajectory_template: |
      你正在审查 Agent 的完整推理轨迹。

      【任务】：{original_query}

      【完整推理轨迹】：
      {full_trajectory}

      【候选答案】：{candidate_answer}

      请按以下维度审视：
      1. 证据链完整性：每个结论是否都有明确的来源支撑？
      2. 逻辑连贯性：推理过程是否存在断裂或跳跃？
      3. 来源可信度：引用的来源是否可靠？
      4. 回答完整性：是否覆盖了问题的所有维度？
      5. 不确定度标注：是否明确区分了确定结论和推测？

      如果证据链有问题，请指出具体哪个环节需要补充或修正。
      如果答案可靠，请输出 APPROVED。
```

**Skill 设计要点（第 4 层）：**
- 在 Skill 的关键决策点嵌入验证步骤，而不是在最后统一检查
- 局部验证用小 prompt（低成本高频），全局验证用大 prompt（高成本低频）
- 验证失败必须有明确的后续行动（修正 / 回退 / 重启），不能只是标记
- 对于高风险场景（金融、医疗、法律），建议使用外部验证模型

---

### 第 5 层：训练策略层（Training Strategy）

**定位：** 如果 Skill 涉及模型微调训练，这一层定义了训练的阶段性策略。对于纯 prompt-based Skill，这一层的原则可用于指导 Skill 的复杂度分层。

```yaml
training_strategy:
  # ──────────────────────────────────────────────
  # Stage 1: Agentic Mid-training
  # ──────────────────────────────────────────────
  stage_1_mid_training:
    description: "在 SFT 之前，预先强化模型的原子 Agent 能力"
    key_insight: "这一步是 MiroThinker-1.7 相比之前版本最大的突破——先让模型学会做好每一步，再训练它走完整条链"
    
    training_targets:
      - capability: "single_turn_planning"
        data: "仅用户查询→结构化计划+首次工具调用"
        purpose: "建立冷启动规划能力"
      
      - capability: "context_conditioned_reasoning"
        data: "完整上下文→下一步推理和决策"
        purpose: "建立基于上下文的推理能力"
      
      - capability: "interleaved_summarization"
        data: "部分观察→中间汇总"
        purpose: "建立信息压缩和聚合能力"
    
    data_quality_control:
      method: "taxonomy_aware_planner_judge"
      steps:
        - "分类器将问题归类"
        - "类别特定标准过滤"
        - "K次重采样"
        - "全部失败则丢弃"
      success_rate_target: "只保留通过所有过滤的高质量数据"
    
    mixing_strategy:
      agentic_data_ratio: "主要部分"
      general_data_ratio: "保留一部分通用指令数据"
      purpose: "防止灾难性遗忘，保持模型的通用能力"
    
    skill_prompt_analogy: |
      如果将这一阶段类比到 prompt-based Skill 设计：
      - 为 Skill 设置「能力检验关卡」：在进入主流程前，先测试每一项原子能力
      - 对于不通过的原子能力，提供额外的 few-shot 示例或微调 prompt
      - 确保 Skill 在每种子能力上都有足够的引导，而不只是整体流程
  
  # ──────────────────────────────────────────────
  # Stage 2: Supervised Fine-Tuning (SFT)
  # ──────────────────────────────────────────────
  stage_2_sft:
    description: "用专家轨迹训练模型执行完整的多轮 Agent 交互"
    
    data_format:
      type: "multi_turn_conversation"
      structure: "User(instruction) ↔ Assistant(thought+action) ↔ User(observation) ↔ ..."
    
    data_cleaning:
      common_noise:
        - "响应内重复：同一回复中出现了重复内容"
        - "响应间重复：不同回复中出现了相同内容"
        - "格式错误：工具名不存在、参数不可解析"
        - "行为偏差：调用未定义的工具、错误后不重试"
      cleaning_pipeline:
        - "规则过滤：基于正则和 schema 检查"
        - "质量评分：对轨迹质量打分，过滤低分轨迹"
        - "人工抽样：对过滤结果进行人工验证"
    
    skill_prompt_analogy: |
      如果将这一阶段类比到 prompt-based Skill 设计：
      - 为 Skill 提供完整的「黄金轨迹」示例
      - 轨迹示例应覆盖多种场景和异常处理
      - 示例中的每一个 thought → action → observation 三元组都是教学材料
  
  # ──────────────────────────────────────────────
  # Stage 3: Direct Preference Optimization (DPO)
  # ──────────────────────────────────────────────
  stage_3_dpo:
    description: "通过偏好数据对齐模型的决策行为与任务目标"
    data: "配对的偏好数据（好的轨迹 vs 差的轨迹）"
    purpose: "让模型学会区分好的和差的推理路径"
    
    skill_prompt_analogy: |
      如果将这一阶段类比到 prompt-based Skill 设计：
      - 在 Skill 中嵌入「选择偏好」指令
      - 例如：优先使用官方来源，宁愿多搜一次也不要猜测
      - 提供正反例对比（好的做法 vs 不好的做法）
  
  # ──────────────────────────────────────────────
  # Stage 4: Reinforcement Learning (GRPO)
  # ──────────────────────────────────────────────
  stage_4_grpo:
    description: "在真实环境中通过强化学习探索和泛化"
    data: "Difficulty-Adaptive Filtering 中最难的问题"
    purpose: "突破 SFT 和 DPO 的天花板，在开放环境中创造性地解决问题"
    
    skill_prompt_analogy: |
      如果将这一阶段类比到 prompt-based Skill 设计：
      - 在 Skill 中设计「探索模式」和「利用模式」
      - 探索模式：允许尝试多种搜索策略和推理路径
      - 利用模式：基于已有的最佳实践执行
      - 难度越高的问题，越倾向于探索模式
  
  # ──────────────────────────────────────────────
  # 难度自适应数据分配
  # ──────────────────────────────────────────────
  difficulty_adaptive_filtering:
    description: "用不同能力的 Agent 测试问题难度，按难度分配给不同训练阶段"
    method: "用弱 Agent 测试，能解出的 → SFT；解不出的用强 Agent 测试，能解出的 → DPO；都解不出的 → RL"
    principle: "简单问题建立基础能力，复杂问题推动能力边界"
    
    classification:
      easy:
        criterion: "弱 Agent 可解"
        destination: "SFT"
      medium:
        criterion: "弱 Agent 不可解，强 Agent 可解"
        destination: "DPO"
      hard:
        criterion: "强 Agent 也不可解"
        destination: "GRPO (RL)"
```

**Skill 设计要点（第 5 层）：**
- 对于 prompt-based Skill，用复杂度分层替代训练阶段
- 简单子任务 → 精简 prompt + 少量示例
- 复杂子任务 → 详细 prompt + 丰富示例 + 验证环节
- 为不同难度层次设计不同的 fallback 和重试策略

---

### 第 6 层：质量保障层（Quality Assurance）

**定位：** 定义 Skill 的评估、监控、迭代机制。确保 Skill 在实践中持续有效。

```yaml
quality_assurance:
  # ──────────────────────────────────────────────
  # 污染防控
  # ──────────────────────────────────────────────
  contamination_prevention:
    description: "防止训练/评估数据被意外泄漏"
    
    strategies:
      source_blocklist:
        description: "在工具层封禁已知的数据泄漏源"
        mechanism: "所有工具统一封禁，无检索路径可绕过"
        update_policy: "动态更新，发现新泄漏源立即加入"
        examples: "HuggingFace 数据集页面（包含基准问题和答案）"
      
      canary_testing:
        description: "在工具输出中检测 canary string"
        action: "发现污染的轨迹视为错误答案"
      
      skill_recommendation: |
        在 Skill 的 prompt 中声明：
        - 明确禁止检索和引用已知包含测试数据的数据源
        - 如果 Skill 用于数据构造，标注数据隔离策略
  
  # ──────────────────────────────────────────────
  # 评估体系
  # ──────────────────────────────────────────────
  evaluation:
    metrics:
      best_pass_at_1:
        description: "多次运行中的最佳成绩"
        usage: "反映模型的最大潜力"
        runs: "通常 3-8 次"
      
      pass_at_1_avg:
        description: "多次运行的平均成绩"
        usage: "反映模型的稳定性"
        runs: "通常 8 次"
        notation: "Pass@1 (Avg@N)"
    
    benchmark_categories:
      open_web_research:
        - "BrowseComp / BrowseComp-ZH：网页浏览和理解"
        - "WebWalkerQA：网页导航和问答"
        - "DeepSearchQA：深度搜索问答"
      
      scientific_reasoning:
        - "GAIA：通用 AI 助手评估"
        - "HLE：人类最后考试"
        - "FrontierScience-Olympiad：前沿科学奥林匹克"
      
      factual_reasoning:
        - "Frames：事实性、检索和推理"
        - "SEAL-0：冲突证据问题"
        - "XBench-DeepSearch：深度搜索基准"
      
      financial_analysis:
        - "FinSearchComp：金融搜索理解"
      
      prediction:
        - "FutureX：未知未来预测"
    
    contamination_protocol:
      - "封禁已知泄漏域名"
      - "Canary string 测试"
      - "被污染的轨迹视为错误"
    
    skill_recommendation: |
      为 Skill 设计评估时：
      - 设计「最佳@1」和「平均@N」两组指标
      - 按任务类型（检索/推理/预测）分类评估
      - 每个评估轮次独立运行，不共享上下文
  
  # ──────────────────────────────────────────────
  # 轨迹追踪
  # ──────────────────────────────────────────────
  trace_collection:
    description: "全面记录 Agent 的交互日志"
    
    logged_fields:
      - "每个 step 的 thought / action / observation"
      - "每步的耗时"
      - "工具调用成功/失败状态"
      - "上下文大小变化"
      - "Episode 重启次数和原因"
    
    purposes:
      - "分析失败模式，改进 Skill"
      - "收集高质量轨迹作为训练数据"
      - "基准评估和性能回归检测"
    
    skill_recommendation: |
      在 Skill 中嵌入日志输出指令：
      - 要求 Agent 在关键步骤输出结构化日志
      - 包含步骤编号、耗时、决策理由、置信度
  
  # ──────────────────────────────────────────────
  # 监控与迭代
  # ──────────────────────────────────────────────
  monitoring:
    progress_tracking:
      description: "长时间运行任务的进度监控"
      tracked_metrics:
        - "完成率"
        - "已用时间"
        - "预估剩余时间"
        - "平均每步耗时"
    
    failure_analysis:
      categories:
        - "工具调用失败：工具不可用或返回错误"
        - "检索不足：未能获取到关键信息"
        - "推理错误：逻辑推导有误"
        - "格式错误：答案格式不符合要求"
        - "超时：达到最大轮次未完成"
      
      root_cause_template: |
        失败分类：{category}
        失败步骤：{step_number}
        直接原因：{immediate_cause}
        根因分析：{root_cause}
        改进建议：{improvement_suggestion}
    
    iteration_cycle:
      steps:
        - "收集失败案例"
        - "分类和根因分析"
        - "确定改进方向（prompt / tool / loop / verification）"
        - "A/B 测试改进效果"
        - "回归测试（确保改进不引入新问题）"
        - "更新 Skill 和文档"
```

**Skill 设计要点（第 6 层）：**
- 每个 Skill 应自带评估用例，不是一个模糊的「感觉好用」
- 记录失败案例比记录成功案例更重要——失败案例是改进的直接输入
- 评估应覆盖正常路径和异常路径
- 为每种工具调用失败设计可量化的监控指标

---

## 四、Skill 设计速查清单

在构建一个新的 Agent Skill 时，按以下清单逐一确认：

### 第 1 层：原子能力
- [ ] 规划能力：Skill 是否要求 Agent 在行动前先制定计划？
- [ ] 推理能力：是否有明确的「思考」和「决策」分离？
- [ ] 工具使用：是否明确定义了可用工具及其正确用法？
- [ ] 总结能力：是否有中间总结和最终答案的格式规范？

### 第 2 层：工具接口
- [ ] 工具描述是否精确、结构化、无歧义？
- [ ] 每个工具是否有 fallback 策略？
- [ ] 工具返回结果是否有长度控制和截断机制？
- [ ] 是否需要轻量摘要模型处理长文本？

### 第 3 层：交互循环
- [ ] 是否有明确的终止条件？
- [ ] 是否实现了上下文管理（区分必须保留和可以丢弃的信息）？
- [ ] 是否有「逃生舱」机制（重启/状态压缩）？
- [ ] 工具调用失败是否有框架层自动纠正？

### 第 4 层：验证
- [ ] 关键决策点是否有验证步骤？
- [ ] 是否有局部验证（单步）和全局验证（整链）？
- [ ] 验证失败是否有明确的后续行动？
- [ ] 是否设计了明确的验证 prompt 模板？

### 第 5 层：训练策略
- [ ] Skill 是否按任务难度进行了复杂度分层？
- [ ] 是否提供了「黄金轨迹」示例？
- [ ] 是否有正反例对比？
- [ ] 是否为探索性任务设计了探索模式？

### 第 6 层：质量保障
- [ ] 是否有评估用例和量化指标？
- [ ] 是否记录结构化日志用于失败分析？
- [ ] 是否有数据污染防控策略？
- [ ] 是否有明确的迭代改进流程？

---

## 五、关键设计原则速记

| # | 原则 | 一句话 |
|---|------|--------|
| 1 | **有效交互** | 提升每一步质量比增加步数更重要 |
| 2 | **近因优先** | 最近5个观察决定下一步，更早的可以丢弃 |
| 3 | **Clean-Slate** | 陷入死循环时，丢弃一切重新开始 |
| 4 | **框架容错** | 工具调用的低级错误在框架层修正，不让模型操心 |
| 5 | **验证内嵌** | 每一步都验证，而不是最后才检查 |
| 6 | **难度分层** | 简单事简单做，难事用更多资源和策略 |
| 7 | **主动防漏** | 在工具层主动封堵数据泄漏，不靠运气 |

---

## 六、参考文献

- MiroThinker v1.0 技术报告：*MiroThinker: Pushing the Performance Boundaries of Open-Source Research Agents via Model, Context, and Interactive Scaling* (arXiv:2511.11793)
- MiroThinker-1.7 & H1 技术报告：*MiroThinker-1.7 & H1: Towards Heavy-Duty Research Agents via Verification* (arXiv:2603.15726)
- MiroFlow 框架论文：*MiroFlow: Towards High-Performance and Robust Open-Source Agent Framework for General Deep Research Tasks* (arXiv:2602.22808)
- ReAct 范式：Yao et al., *ReAct: Synergizing Reasoning and Acting in Language Models* (2022)
- 项目仓库：https://github.com/MiroMindAI/MiroThinker
- 项目仓库：https://github.com/MiroMindAI/MiroFlow

---

> **文档版本：** v1.0  
> **创建日期：** 2026-06-04  
> **设计源：** MiroThinker 项目深度分析  
> **文档目标：** 为 LLM 提供可学习、可执行的 Agent Skill 设计框架
