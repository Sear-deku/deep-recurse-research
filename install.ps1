param(
  [ValidateSet("codex", "cursor", "both")]
  [string]$Agent = "both",
  [string]$Target = "",
  [switch]$DryRun,
  [switch]$NoBackup
)

$ErrorActionPreference = "Stop"

$SkillName = "deep-recurse-research"
$BaseUrl = "https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main"

function Get-Timestamp {
  Get-Date -Format "yyyyMMddHHmmss"
}

function Install-ToRoot {
  param([string]$Root)

  $dest = Join-Path $Root $SkillName
  $backup = "$dest.backup-$(Get-Timestamp)"

  if ($DryRun) {
    Write-Host "[dry-run] install to $dest"
    if (Test-Path $dest) {
      if ($NoBackup) {
        Write-Host "[dry-run] would refuse existing directory"
      } else {
        Write-Host "[dry-run] would backup to $backup"
      }
    }
    return
  }

  New-Item -ItemType Directory -Force -Path $Root | Out-Null

  if (Test-Path $dest) {
    if ($NoBackup) {
      throw "Refusing to overwrite existing skill directory: $dest"
    }
    Rename-Item -LiteralPath $dest -NewName (Split-Path -Leaf $backup)
    Write-Host "Backed up existing skill to $backup"
  }

  New-Item -ItemType Directory -Force -Path $dest | Out-Null
  Invoke-WebRequest -Uri "$BaseUrl/skill/$SkillName/SKILL.md" -OutFile (Join-Path $dest "SKILL.md")
  Write-Host "Installed $SkillName to $dest"
}

if ($Target) {
  Install-ToRoot -Root $Target
} else {
  if ($Agent -eq "codex" -or $Agent -eq "both") {
    Install-ToRoot -Root (Join-Path $HOME ".codex\skills")
  }
  if ($Agent -eq "cursor" -or $Agent -eq "both") {
    Install-ToRoot -Root (Join-Path $HOME ".cursor\skills")
  }
}

if (-not $DryRun) {
  Write-Host "Done. Restart or refresh your AI agent if it does not discover new skills immediately."
}
