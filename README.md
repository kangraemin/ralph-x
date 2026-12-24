# Ralph-X

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[한국어](README.ko.md)

Ralph-X is a plugin for [Claude Code](https://docs.anthropic.com/en/docs/claude-code), Anthropic's AI coding tool, for work that takes many rounds. You describe the task, the steps and the finish line in a short conversation, and it writes and starts a script that repeats those steps until the checklist is done or the round limit is reached.

```
/ralph-x

Task?        →  Improve the Kaggle score
Steps?       →  Analyze (/browse) → Develop → Verify
Iterations?  →  15
Done when?   →  CV score above the baseline, submission file created
```

## Install

```bash
claude plugin marketplace add kangraemin/ralph-x
claude plugin install ralph-x@ralph-x
```

Then type `/ralph-x` in Claude Code. `/update-ralph-x` checks for a newer version.

## What it asks

| Question | Choices |
|---|---|
| Where to run | Background script (default) or the current session |
| Steps | Quick (one step), Standard (analyze, develop, verify), Thorough (analyze, design, develop, review, test), Custom, or a saved preset |
| Skill per step (Custom) | For example `/browse` or `/review`, or none |
| Model (background only) | `sonnet` (default), `opus`, `haiku` or a full model name |
| Maximum rounds | 10 by default |
| Finish line | A checklist you dictate |

After you confirm, the script starts right away and the setup is saved as a preset for next time.

## How it works

In one long prompt, a heavy step such as web crawling can crowd out the rest. Ralph-X runs every step as its own `claude -p` process (Claude Code answering one prompt, then exiting), so each one starts with a short prompt and a fresh context. The core of the generated script looks like this:

```bash
for i in $(seq 1 $MAX_ITER); do
  # stop early once no "- [ ]" item is left in checklist.md
  claude -p --model "$MODEL" "$(cat "$PROMPT_DIR/step1.txt")"
  claude -p --model "$MODEL" "$(cat "$PROMPT_DIR/step2.txt")"
  claude -p --model "$MODEL" "$(cat "$PROMPT_DIR/step3.txt")"
done
```

- **Memory lives in files.** Each step reads `log.md` first and adds a summary at the end, which is how one process learns what the last one did.
- **The checklist ends the loop.** The last step ticks off finished items. Before each round, the script stops if none are left.
- **Prompts are kept with the run.** They are saved in the run folder rather than `/tmp`, so a long run doesn't lose them to a system cleanup.
- **Steps can run less often.** A step can be set to run only every third round, for example.
- **Runs don't overwrite each other.** A folder name already in use gets `-2`, `-3` and so on. If another loop is running in the project, Claude is told to warn you and ask whether to stop it, run both or cancel.

The plugin is a set of instructions for Claude, not a program. The template it follows is in [`skills/ralph-x/SKILL.md`](skills/ralph-x/SKILL.md).

## Files

Everything goes in `ralph-x-runs/` in your project, which is added to `.gitignore`.

| File | Purpose |
|---|---|
| `<run>/run.sh` | The generated script (background mode) |
| `<run>/prompts/` | One prompt per step (background mode) |
| `<run>/log.md` | Notes passed between steps |
| `<run>/checklist.md` | Finish conditions |
| `<run>/session-state.json` | Round counter (current-session mode) |
| `presets.json` | Saved setups |

## Current-session mode

Here Claude does the rounds in the open conversation instead of starting new processes. A Stop hook, [`hooks/ralph-x-gate.sh`](hooks/ralph-x-gate.sh), is meant to block Claude from ending its turn while rounds and checklist items remain.

**Register the hook yourself.** The bundled [`hooks/hooks.json`](hooks/hooks.json) doesn't follow the [documented plugin hook format](https://code.claude.com/docs/en/plugins/components), so installing the plugin probably doesn't turn it on. The hook needs `jq`. Download it:

```bash
curl -fsSL https://raw.githubusercontent.com/kangraemin/ralph-x/main/hooks/ralph-x-gate.sh -o ~/.claude/ralph-x-gate.sh
```

Then add this to `~/.claude/settings.json`, next to any hooks you already have:

```json
{
  "hooks": {
    "Stop": [
      { "hooks": [{ "type": "command", "command": "bash ~/.claude/ralph-x-gate.sh" }] }
    ]
  }
}
```

### If you have other Stop hooks

Another Stop hook, such as one that asks for a commit, can drown out the "keep going" message, and Claude may stop the loop. To prevent that, add this near the top of your other hook, after it has read its input into `INPUT`:

```bash
# Skip while a Ralph-X loop is active
CWD=$(echo "$INPUT" | jq -r '.cwd // ""')
if [ -n "$CWD" ]; then
  for sf in "$CWD"/ralph-x-runs/*/session-state.json; do
    [ -f "$sf" ] || continue
    if [ "$(jq -r '.active // false' "$sf")" = "true" ]; then
      exit 0
    fi
  done
fi
```

## Limits

- **Usage adds up.** A run makes up to rounds × steps `claude -p` calls. There is no per-step turn limit.
- **Permissions are yours to set.** The script passes no permission flags, so each step runs with your own Claude Code settings.
- **An error ends the run.** The script stops if a step exits with an error.
- **The hook blocks once per stop.** It doesn't block again when Claude tries to stop right after being blocked.
- **The session ID is a guess.** Current-session mode takes the most recent session file it finds, so with several sessions open the hook may not match the right one.

## License

[MIT](LICENSE)
