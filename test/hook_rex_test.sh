#!/bin/sh
set -eu
if [ -z "${REX_BIN_DIR:-}" ]; then exit 0; fi
: "${REX_BLOCK:?Run this test in a Rex terminal}"
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
state=$(mktemp -d)
trap 'rm -rf "$state"' EXIT
export XDG_STATE_HOME="$state"
pid=$("$REX_BIN_DIR/rex" 'do' --json -e '
  local block_id = os.getenv("REX_BLOCK")
  for _, session in ipairs(assert(rex.call("session.list", {})).sessions) do
    assert(rex.call("session.attach", { session_id = session.session_id }))
    for _, block in ipairs(assert(rex.call("session.list_blocks", { session_id = session.session_id })).blocks) do
      if block.block_id == block_id then
        local terminal = assert(rex.call("com.superlogical.terminal.process", {
          session_id = session.session_id, block_id = block_id, args = {}
        }))
        return assert(terminal.foreground).pid
      end
    end
  end
  error("pane not found")
')
record=$state/rex-agent-relay/agents/${REX_BLOCK#block:}.json
output=$(printf '%s' '{"transcript_path":"/tmp/rex-transcript.jsonl","cwd":"/tmp/rex-project","session_id":"rex-session"}' |
  "$REX_BIN_DIR/rex" 'do' "$root/hooks/session-start.lua" agent=claude pid="$pid")
[ -z "$output" ]
cp "$record" "$state/expected.json"
output=$(printf '%s' '{"transcript_path":"/tmp/nested.jsonl","cwd":"/tmp/rex-project","session_id":"nested-session"}' |
  "$REX_BIN_DIR/rex" 'do' "$root/hooks/session-start.lua" agent=codex pid="$((pid + 1))")
[ -z "$output" ]
cmp "$state/expected.json" "$record"
grep -F '"agent":"claude"' "$record" > /dev/null
grep -F '"session_id":"rex-session"' "$record" > /dev/null
