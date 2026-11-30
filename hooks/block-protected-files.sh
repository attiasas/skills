#!/bin/bash
# Hook for Cursor and Claude Code: blocks reads/writes of files listed in
# protected-files.conf (next to this script in the repo, even when run through
# a symlink; override with PROTECTED_FILES_CONF). Exit 2 = block, reason on
# stderr. Fails open if jq or the conf is missing.
self="$0"; [ -L "$self" ] && self="$(readlink "$self")"
conf="${PROTECTED_FILES_CONF:-$(cd "$(dirname "$self")" && pwd)/protected-files.conf}"
[ -r "$conf" ] && command -v jq >/dev/null || exit 0

in=$(cat)
event=$(jq -r '.hook_event_name // ""' <<<"$in")
tool=$(jq -r '.tool_name // ""' <<<"$in")
case "$event:$tool" in
  beforeReadFile:*|*:Read)                          action=read ;;
  *:Write|*:Delete|*:Edit|*:MultiEdit|*:NotebookEdit) action=write ;;
  *)                                                exit 0 ;;
esac

# Every candidate path: top-level file_path plus any string inside tool_input.
paths=$(jq -r '[.file_path?, (.tool_input? | .. | strings)] | map(select(. != null)) | .[]' <<<"$in")

while IFS= read -r line; do
  case "$line" in ''|\#*) continue ;; esac
  scope="${line%% :: *}"; rest="${line#* :: }"
  pattern="${rest%% :: *}"; message="${rest#* :: }"
  [ "$scope" = all ] || [ "$scope" = "$action" ] || continue
  if grep -qE -- "$pattern" <<<"$paths"; then
    echo "Blocked: $message" >&2
    exit 2
  fi
done < "$conf"
exit 0
