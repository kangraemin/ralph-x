#!/bin/bash
# Stop 훅 등록 형식과 동작 확인. Usage: bash scripts/test-hook.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CMD=$(jq -r '.hooks.Stop[0].hooks[0].command' "$ROOT/hooks/hooks.json")
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
run() { echo "{\"cwd\":\"$TMP\",\"session_id\":\"s1\"}" | CLAUDE_PLUGIN_ROOT="$ROOT" bash -c "$CMD"; }

[ -z "$(run)" ] || { echo "FAIL: 루프가 없는데 출력이 있음"; exit 1; }
[ -z "$(ls -A "$TMP")" ] || { echo "FAIL: 루프가 없는데 파일이 생김"; exit 1; }

mkdir -p "$TMP/ralph-x-runs/r1"
echo '- [ ] todo' > "$TMP/ralph-x-runs/r1/checklist.md"
echo '{"active":true,"session_id":"s1","max_iterations":3,"current_iteration":1,"run_id":"r1","checklist_file":"ralph-x-runs/r1/checklist.md"}' > "$TMP/ralph-x-runs/r1/session-state.json"
[ "$(run | jq -r .decision)" = "block" ] || { echo "FAIL: 진행 중인 루프를 막지 않음"; exit 1; }
echo "PASS"
