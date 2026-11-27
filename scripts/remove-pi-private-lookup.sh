#!/usr/bin/env bash
set -euo pipefail

# Migrate only the documented Pi command reference. Preserve other logins.
auth_file="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}/auth.json"
[[ -f "$auth_file" ]] || exit 0
old_command="!op read --no-newline 'op://Private/tnp6iehqxngjupd4ejqq7b63nm/credential'"
match='.openrouter.type == "api_key" and .openrouter.key == $old'
if jq -e --arg old "$old_command" "$match" "$auth_file" >/dev/null; then
  auth_file=$(realpath "$auth_file")
  updated=$(mktemp "$auth_file.XXXXXX")
  trap 'rm -f "$updated"' EXIT
  jq 'del(.openrouter)' "$auth_file" > "$updated"
  mv "$updated" "$auth_file"
  echo "Removed the old Pi OpenRouter lookup."
else
  status=$?
  [[ $status == 1 ]] || exit "$status"
  echo "No matching Private-vault command in Pi's auth file."
fi
