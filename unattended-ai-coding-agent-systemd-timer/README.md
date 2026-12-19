# Claude Code Cron Job on a systemd Timer: Exit 0 Is Not Success

Article: <https://hostry.com/blog/unattended-ai-coding-agent-systemd-timer/>

## Tested on

- Claude Code 2.1.337, Codex CLI 0.175.0, systemd 255, Ubuntu 24.04

Stands are containers or chroots built by the setup script in `lab/` (no real VPS unless the article says so). Versions differ on your system; the article explains which differences matter.

## Files

| File | What it is |
|---|---|
| `lab/run-agent.sh` | run-agent.sh - one unattended `claude -p` job. The run counts as failed unless ALL hold: |
| `lab/setup-env.sh` | Lab environment only: installs the two CLIs into a throwaway prefix and |
| `lab/sig-test.sh` | Signal and timeout behaviour of `claude -p` against an API endpoint that never answers. |
| `lab/sig-test2.sh` | Direct-signal tests: the signal goes to the claude process itself (exec, no wrapper shell). |
| `lab/stubs/a-exit0-empty` | stub CLI for the wrapper test: ignores its arguments, emits one documented outcome |
| `lab/stubs/b-denials` | stub CLI for the wrapper test: ignores its arguments, emits one documented outcome |
| `lab/stubs/c-is-error-sigint-shape` | stub CLI for the wrapper test: ignores its arguments, emits one documented outcome |
| `lab/stubs/d-budget-rc0` | stub CLI for the wrapper test: ignores its arguments, emits one documented outcome |
| `lab/stubs/d2-budget-rc1` | stub CLI for the wrapper test: ignores its arguments, emits one documented outcome |
| `lab/stubs/e-success-no-commit` | stub CLI for the wrapper test: ignores its arguments, emits one documented outcome |
| `lab/stubs/f-success-commit` | stub CLI for the wrapper test: ignores its arguments, emits one documented outcome |
| `lab/stubs/g-text-notloggedin` | stub CLI for the wrapper test: ignores its arguments, emits one documented outcome |
| `lab/stubs/h-slow-success` | stub CLI for the wrapper test: ignores its arguments, emits one documented outcome |
| `lab/stubs/i-sigterm-143` | stub CLI for the wrapper test: ignores its arguments, emits one documented outcome |
| `units/agent-alert@.service` | systemd unit: Alert: %i failed (as published in the article) |
| `lab/units/repo-tidy-agent.service` | systemd unit: Unattended coding agent run (repo tidy) |
| `units/repo-tidy-agent.timer` | systemd unit: Weekday repo tidy run (as published in the article) |

Scripts in `lab/` build or change disposable test systems; read them before running anything, and do not run them on a production server.
