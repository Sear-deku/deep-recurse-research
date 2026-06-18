# deep-recurse-research

Installable AI skill for deep recursive research. It helps Codex/Cursor-style agents run a structured research loop: search, understand, write atomic notes, discover follow-up concepts, and produce a final insight report.

## Install

With npm:

```bash
npx deep-recurse-research install
```

From GitHub:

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
npx deep-recurse-research install --agent codex
npx deep-recurse-research install --agent cursor
npx deep-recurse-research install --target /path/to/skills
npx deep-recurse-research install --dry-run
npx deep-recurse-research install --no-backup
```

`--target` installs to `<target>/deep-recurse-research`, which is useful for other AI agents that use a skill folder convention.

## Use

After installation, restart or refresh your AI agent if needed. Then ask for work such as:

```text
深度调研：某个产品/公司/概念的底层逻辑
```

The skill itself is intentionally small and contains only the research workflow. Development notes, evaluations, and sample research outputs are not included in this package.
