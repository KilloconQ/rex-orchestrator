# rex-orchestrator

A [Claude Code](https://claude.com/claude-code) skill that turns [Rex](https://www.superlogical.com/rex) into a multi-agent orchestrator: the coordinator Claude spawns parallel `claude` workers in Rex tabs, optionally one git worktree each, waits for them, and collects their output.

## Install

Requires Rex (run Claude Code inside a Rex terminal), `claude`, `git`, and `jq`.

```sh
git clone https://github.com/KilloconQ/rex-orchestrator ~/.claude/skills/rex-orchestrator
```

The path matters: `orch.lua` reads `~/.claude/skills/rex-orchestrator/flags`.

## Use

Ask Claude to orchestrate ("split this into 3 workers"). It loads `SKILL.md` and runs one of:

**Batch (headless, parallel)** with `orch.lua`:

```sh
rex do ~/.claude/skills/rex-orchestrator/orch.lua --args '{
  "tasks": [
    {"name": "a", "dir": "/path/to/repo", "worktree": true, "prompt": "..."},
    {"name": "b", "dir": "/path/to/repo", "worktree": true, "prompt": "..."}
  ],
  "timeout": 1800
}'
```

One tab per task, `claude -p` in each, returns `[{name, dir, exit_code, output}]` (`timeout: true` if unfinished). With `worktree: true` each task gets its own branch in `<repo>-worktrees/<name>`.

**Interactive (steerable)** with `rex-orch`: `spawn`, `status`, `wait`, `result`, `peek`, `send`, `clean`. See `SKILL.md`.

## Permissions

Workers run with the flags in [`flags`](flags): `--permission-mode auto` plus a deny list (`git push`, `git reset --hard`, `git clean`, `rm -r/-rf`). The deny list is prefix patterns, not a sandbox. Other routes such as `find -delete` are not covered. The worktree is the real barrier: review each diff before merging. Override with the `flags` arg (Lua) or `REX_ORCH_CLAUDE_ARGS` (shell).

New folders trigger Claude's "trust this folder" prompt once; interactive workers wait on it until you confirm.

## License

MIT
