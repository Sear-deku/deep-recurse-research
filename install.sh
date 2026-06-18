#!/usr/bin/env sh
set -eu

SKILL_NAME="deep-recurse-research"
BASE_URL="https://raw.githubusercontent.com/Sear-deku/deep-recurse-research/main"
AGENT="both"
TARGET=""
NO_BACKUP="0"
DRY_RUN="0"

usage() {
  cat <<USAGE
Usage:
  install.sh [--agent codex|cursor|both] [--target <dir>] [--dry-run] [--no-backup]
USAGE
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --agent)
      AGENT="$2"
      shift 2
      ;;
    --target)
      TARGET="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN="1"
      shift
      ;;
    --no-backup)
      NO_BACKUP="1"
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

case "$AGENT" in
  codex|cursor|both) ;;
  *)
    echo "--agent must be one of codex, cursor, both" >&2
    exit 1
    ;;
esac

timestamp() {
  date +"%Y%m%d%H%M%S"
}

download() {
  url="$1"
  dest="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$url" -o "$dest"
  elif command -v wget >/dev/null 2>&1; then
    wget -q "$url" -O "$dest"
  else
    echo "curl or wget is required" >&2
    exit 1
  fi
}

install_to_root() {
  root="$1"
  dest="$root/$SKILL_NAME"
  backup="$dest.backup-$(timestamp)"

  if [ "$DRY_RUN" = "1" ]; then
    echo "[dry-run] install to $dest"
    if [ -e "$dest" ]; then
      if [ "$NO_BACKUP" = "1" ]; then
        echo "[dry-run] would refuse existing directory"
      else
        echo "[dry-run] would backup to $backup"
      fi
    fi
    return
  fi

  mkdir -p "$root"
  if [ -e "$dest" ]; then
    if [ "$NO_BACKUP" = "1" ]; then
      echo "Refusing to overwrite existing skill directory: $dest" >&2
      exit 1
    fi
    mv "$dest" "$backup"
    echo "Backed up existing skill to $backup"
  fi

  mkdir -p "$dest"
  download "$BASE_URL/skill/$SKILL_NAME/SKILL.md" "$dest/SKILL.md"
  echo "Installed $SKILL_NAME to $dest"
}

if [ -n "$TARGET" ]; then
  install_to_root "$TARGET"
else
  if [ "$AGENT" = "codex" ] || [ "$AGENT" = "both" ]; then
    install_to_root "$HOME/.codex/skills"
  fi
  if [ "$AGENT" = "cursor" ] || [ "$AGENT" = "both" ]; then
    install_to_root "$HOME/.cursor/skills"
  fi
fi

if [ "$DRY_RUN" != "1" ]; then
  echo "Done. Restart or refresh your AI agent if it does not discover new skills immediately."
fi
