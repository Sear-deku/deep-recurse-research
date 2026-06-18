# deep-recurse-research

Installable AI skill for deep recursive research. It helps Codex/Cursor-style agents run a structured research loop: search, understand, write atomic notes, discover follow-up concepts, and produce a final insight report.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.sh | sh
```

Windows PowerShell:

```powershell
irm https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.ps1 | iex
```

By default, the installer writes to both:

- `~/.codex/skills/deep-recurse-research`
- `~/.cursor/skills/deep-recurse-research`

Existing installs are backed up with a timestamp before the new skill is installed.

## Options

```bash
curl -fsSL https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.sh | sh -s -- --agent codex
curl -fsSL https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.sh | sh -s -- --agent cursor
curl -fsSL https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.sh | sh -s -- --target /path/to/skills
curl -fsSL https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.sh | sh -s -- --dry-run
curl -fsSL https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.sh | sh -s -- --no-backup
```

`--target` installs to `<target>/deep-recurse-research`, which is useful for other AI agents that use a skill folder convention.

PowerShell options can be passed after downloading the script:

```powershell
$script = irm https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main/install.ps1
Invoke-Expression "$script -Agent codex"
```

## Use

After installation, restart or refresh your AI agent if needed. Then ask for work such as:

```text
深度调研：某个产品/公司/概念的底层逻辑
```

The skill itself is intentionally small and contains only the research workflow. Development notes, evaluations, and sample research outputs are not included in this package.
