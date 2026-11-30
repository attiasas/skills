#!/usr/bin/env bash
set -euo pipefail

# Install the shared hooks from this repo into Cursor and Claude Code.
# Symlinks hooks/block-protected-files.sh into each harness's hooks directory
# and registers it in that harness's config. Safe to re-run: it replaces its
# own earlier entries and leaves every other hook alone.
#
#   ~/.cursor/hooks.json       preToolUse + beforeReadFile
#   ~/.claude/settings.json    PreToolUse
#
# Needs jq (the hook needs it too). Refuses to replace a real file at the
# symlink target.

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$REPO/hooks/block-protected-files.sh"
NAME="block-protected-files.sh"

if ! command -v jq >/dev/null; then
  echo "error: jq is required (brew install jq / apt install jq)." >&2
  exit 1
fi

# merge <config-file> <jq filter>: apply the filter, creating the file if missing.
merge() {
  local file="$1" filter="$2" tmp
  [ -s "$file" ] || echo '{}' > "$file"
  tmp="$(mktemp)"
  jq --arg c "$target" --arg n "$NAME" "$filter" "$file" > "$tmp" && mv "$tmp" "$file"
  echo "registered in $file"
}

# Shared jq helper: true for an entry that already points at our script.
OURS='def ours: ((.command // "") | endswith($n)) or any(.hooks[]?; (.command // "") | endswith($n));'

for H in cursor claude; do
  dir="$HOME/.$H/hooks"
  target="$dir/$NAME"
  mkdir -p "$dir"
  if [ -e "$target" ] && [ ! -L "$target" ]; then
    echo "skip $H: $target exists and is not a symlink. Remove it and re-run." >&2
    continue
  fi
  ln -sfn "$SCRIPT" "$target"
  echo "linked $NAME ($dir)"

  if [ "$H" = cursor ]; then
    merge "$HOME/.cursor/hooks.json" "$OURS"'
      .version //= 1 | .hooks //= {}
      | .hooks.preToolUse = ((.hooks.preToolUse // []) | map(select(ours | not)))
          + [{command: $c, matcher: "Write|Read|Delete"}]
      | .hooks.beforeReadFile = ((.hooks.beforeReadFile // []) | map(select(ours | not)))
          + [{command: $c}]'
  else
    merge "$HOME/.claude/settings.json" "$OURS"'
      .hooks //= {}
      | .hooks.PreToolUse = ((.hooks.PreToolUse // []) | map(select(ours | not)))
          + [{matcher: "Edit|Write|MultiEdit|NotebookEdit|Read",
              hooks: [{type: "command", command: $c}]}]'
  fi
done
