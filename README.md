# deep-recurse-research

一个可安装的 AI Agent 深度递归调研 Skill。它会帮助 Codex、Cursor 等支持 Skill 目录的 Agent 执行结构化研究流程：搜索理解、写作洞察、生成原子笔记、发现后续子概念，并最终产出综合洞察报告。

这个公开包只包含深度调研功能本身，不包含开发过程、评估记录或样例调研产物。

## 安装

```bash
curl -fsSL https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.sh | sh
```

Windows PowerShell：

```powershell
irm https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.ps1 | iex
```

默认会同时安装到：

- `~/.codex/skills/deep-recurse-research`
- `~/.cursor/skills/deep-recurse-research`

如果本地已经存在同名 Skill，安装器会先把旧目录备份为带时间戳的目录，然后再安装新版。

## 安装选项

```bash
curl -fsSL https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.sh | sh -s -- --agent codex
curl -fsSL https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.sh | sh -s -- --agent cursor
curl -fsSL https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.sh | sh -s -- --target /path/to/skills
curl -fsSL https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.sh | sh -s -- --dry-run
curl -fsSL https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.sh | sh -s -- --no-backup
```

参数说明：

- `--agent codex`：只安装到 Codex Skill 目录
- `--agent cursor`：只安装到 Cursor Skill 目录
- `--agent both`：同时安装到 Codex 和 Cursor，默认值
- `--target /path/to/skills`：安装到自定义 Skill 根目录，即 `<target>/deep-recurse-research`
- `--dry-run`：只预览将要执行的安装动作，不写入文件
- `--no-backup`：如果目标目录已存在，则拒绝覆盖

PowerShell 如果需要传参，可以先下载脚本再执行：

```powershell
$script = irm https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.ps1
Invoke-Expression "$script -Agent codex"
```

## 使用方式

安装后，如果 Agent 没有立刻发现新 Skill，请重启或刷新 Agent。之后可以直接提出类似请求：

```text
深度调研：某个产品/公司/概念的底层逻辑
帮我彻底搞清楚：某个行业为什么会这样发展
递归研究：某个技术路线的演变、竞争格局和未来趋势
```

这个 Skill 适合需要超越一次性信息整理的研究任务；如果只是问“XX 是什么”这类简单名词解释，通常不需要触发它。
