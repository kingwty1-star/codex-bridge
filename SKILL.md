---
name: codex-bridge
description: >-
  Run and control the user's local OpenAI Codex CLI on Windows to delegate
  analysis, code/document review, file edits, or multi-turn sessions and return
  the results. Use whenever the user asks to connect to Codex, run a task on
  Codex, ask Codex for a second opinion, or resume a Codex session.
---

# Local Codex Bridge (Windows)

Use this skill whenever the user wants Antigravity to delegate a task to their
local OpenAI Codex instance and return the result.

## Why Use the Helper Script

On this machine:
- `codex.exe` is not on the default system `PATH`; it is bundled inside the
  VS Code OpenAI extension (`%USERPROFILE%\.vscode\extensions\openai.chatgpt-*\bin\windows-x86_64\codex.exe`)
  and shares `%USERPROFILE%\.codex` auth, config, and session history with the
  Codex Desktop app.
- Running `codex exec` directly in non-interactive shells can hang on
  `Reading additional input from stdin...` unless the prompt is piped via UTF-8
  stdin with `-`.
- Calling Codex requires access to `%USERPROFILE%\.codex` and network access to
  OpenAI, so run the helper script with `BypassSandbox: true` (and set a
  generous `NotificationTimeoutSeconds`, e.g. `180`, because Codex uses high
  reasoning effort by default).

The helper script [run_codex.ps1](./scripts/run_codex.ps1) automatically finds
the newest `codex.exe`, configures UTF-8 encoding, pipes the prompt cleanly to
stdin, and forwards all options.

## Quick Health Check

Verify the resolved binary path, version, and ChatGPT login status:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.agents\skills\codex-bridge\scripts\run_codex.ps1" -CheckOnly
```

## Running a Task on Codex

### 1. Read-Only Analysis / Second Opinion (Default, Safe)

Uses `--sandbox read-only` and `--ephemeral` (does not clutter the user's Codex
Desktop session history):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.agents\skills\codex-bridge\scripts\run_codex.ps1" -WorkDir "<abs-workdir>" -Prompt "<task instructions>"
```

For long or multi-line prompts (recommended to avoid PowerShell quoting issues),
write the prompt to a UTF-8 file in the conversation scratch directory and pass
`-PromptFile`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.agents\skills\codex-bridge\scripts\run_codex.ps1" -WorkDir "<abs-workdir>" -PromptFile "<path-to-prompt.txt>" -OutputLastMessage "<path-to-reply.md>"
```

### 2. Allowing Codex to Edit Files

Only enable when the user explicitly wants Codex to modify or create files:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.agents\skills\codex-bridge\scripts\run_codex.ps1" -WorkDir "<abs-workdir>" -Sandbox workspace-write -PromptFile "<path-to-prompt.txt>"
```

### 3. Persisting & Resuming Sessions (Visible in Codex Desktop)

Add `-Persist` on the first turn so Codex records the session ID (printed as
`session id: <uuid>` in stdout) and syncs it to Codex Desktop:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.agents\skills\codex-bridge\scripts\run_codex.ps1" -WorkDir "<abs-workdir>" -Persist -PromptFile "<path-to-prompt.txt>"
```

Resume that session on follow-up turns using `-Resume <session-id>` or `-Resume last`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.agents\skills\codex-bridge\scripts\run_codex.ps1" -WorkDir "<abs-workdir>" -Resume "<session-id>" -PromptFile "<path-to-followup.txt>"
```

## Optional Flags

- `-Model <name>`: Override the default model from `~/.codex/config.toml`.
- `-ReasoningEffort <low|medium|high|xhigh>`: Override reasoning effort (use
  `medium` or `low` for fast quick checks).
- `-Json`: Emit JSONL event stream on stdout.
- `-OutputLastMessage <path>`: Save Codex's clean final reply to a file (useful
  for avoiding duplicated log lines).

## Operational Guidelines

1. Default to `-Sandbox read-only` unless the user asks Codex to edit files.
2. Default to ephemeral runs (omit `-Persist`) unless the user wants multi-turn
   continuity or visibility in Codex Desktop.
3. For multi-line or Chinese prompts containing quotes, always prefer
   `-PromptFile` (written as UTF-8) over inline `-Prompt`.
4. Always run the script with `BypassSandbox: true` and do not poll in a loop
   while waiting for Codex to finish—let the background task completion event
   wake you up.
5. Summarize or return Codex's response clearly to the user, and include the
   `session id` whenever `-Persist` was used.
