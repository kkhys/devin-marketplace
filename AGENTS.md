# AGENTS.md

Guidance for an agent working in this repository. Devin reads this file as a rule; Claude Code reads it through `CLAUDE.md`.

## Overview

A Devin plugin marketplace with one plugin, `base`: an always-on entry rule, the playbooks, principles and tools it routes to, six tool skills, five subagents and two hooks. It is a port of `plugins/base` of `kkhys/claude-code-marketplace` (commit `f18ae17`). The user types no slash command: a request in words is routed by the entry rule.

What goes where: the plugin holds the way of working that is right in any repository. A fact about one repository (its test and lint commands, its layout, how a change is verified there) goes into that repository's own `AGENTS.md` or `CLAUDE.md`, never into the plugin.

Before writing or changing a skill, a playbook, a principle, a rule, an agent definition or this file, follow `plugins/base/skills/mode/playbooks/authoring-a-skill.md`.

## Layout

```
.devin-plugin/plugin.json     # The repository root is a meta-plugin: requiredPlugins lists ./plugins/base
plugins/base/
  .devin-plugin/plugin.json   # name, version, description. Nothing else: Devin finds the rest by its default places
  rules/mode.md               # The entry: an always-on rule, in the context of every session
  hooks.json                  # SessionStart gives the mode directory, Stop cleans up merged branches
  agents/                     # comment-reviewer, verifier, qa-recorder, outsider-a, outsider-b
  scripts/                    # The hooks' scripts, lib/ shared by skills, tests
  skills/
    mode/                     # Not a skill (no SKILL.md): the documents the entry routes to
      rules.md  profiles.md  worker.md  artifact-templates.md
      playbooks/  principles/  tools/  references/  scripts/
    babysit/  fix-review/  post-review/  conflicts/  pr-qa/  illustrate/   # Tool skills
```

`skills/mode/` keeps the layout of the Claude Code plugin on purpose. Scripts resolve the shared lib as `"${SCRIPT_DIR}/../../../scripts/lib"`, playbooks write paths from the mode directory, and a diff against the upstream stays readable.

## How Devin differs, and what the port did about it

| Claude Code | Devin | Here |
| --- | --- | --- |
| A SessionStart hook prints the entry skill; it runs again after a compaction | SessionStart fires on startup and resume only, puts text into the context only as `hookSpecificOutput.additionalContext`, and runs in the background in a cloud session | The entry is `rules/mode.md` (`trigger: always_on`). The hook gives only the absolute path of the mode directory, and writes it to `$XDG_STATE_HOME/base-mode-devin/mode-dir`, which the rule names as the fallback |
| `${CLAUDE_SKILL_DIR}`, `` !`cmd` `` | Neither. Only `$ARGUMENTS` and `$1`–`$9` | Every path is written as `<mode のディレクトリ>/…`; a command a skill needs is a step the agent runs |
| `when_to_use`, `allowed-tools: Bash(gh:*)` | No `when_to_use`. `allowed-tools` takes Devin tool names (`read`, `edit`, `write`, `grep`, `glob`, `exec`); a Claude Code name is dropped without an error | Trigger phrases are in `description`; commands are approved under `permissions.allow` as `Exec(<prefix>)` |
| Agents listed in the manifest; `maxTurns`, `effort`, `isolation: worktree`, `skills` | Agents are read from `agents/` at the plugin root only, locally only; those four keys are ignored | Agents are in `agents/`. The verifier makes its own worktree in its first step; the QA recorder reads `pr-qa/SKILL.md` itself |
| The Agent tool takes a model | `run_subagent` takes a profile, never a model | `outsider-a` and `outsider-b` pin two different models; a playbook that wants another model names them. A model is written in an agent's `model` line and nowhere else |
| `isolation: "worktree"` on a call | No isolation for a subagent; a background subagent is refused every tool not already approved | The main agent makes a worktree per writing worker and passes its path (`rules.md`) |
| Official skills `simplify`, `run`, `code-review`, `security-review` | None | `tools/simplify.md`, `run.md`, `code-review.md`, `security-review.md`, written for this port |
| The `loop` skill | `/loop` was removed; `/goal` is typed by the user | A background `sleep` wakes the agent (`autonomous-run.md`) |
| Transcripts as `.jsonl` files | SQLite, format not published | The audit of a decision log checks git, gh and the evidence files; an `--export` file is read when there is one |
| `[from Claude Code]`, `Claude_Code` badges | — | `[from Devin]`, `Devin` badges. A thread Claude Code answered still counts as answered (`scripts/lib/unresolved-threads.jq`) |
| State under `base-mode/`, `claude-babysit-pr/` | — | `base-mode-devin/`, `devin-babysit-pr/`, so the two plugins never share a progress note, a reflect log or a watcher's state |

Not ported: `evals/` (Devin has no `plugin eval`), `headless-run.sh` (`devin -p` has no JSON stream to stop on, and its exit condition is undocumented), `run-paths.sh transcript`, the Claude Code cloud-thread branches, the `pr-review-toolkit` helpers.

## Not verified in a Devin session

Everything below needs a logged-in Devin, which the port did not have. Verified without one, on Devin CLI v3000.18.13: `devin skills list`, `devin rules list` and `devin doctor` read every skill, the rule and the five agents without a warning, with the plugin's directories copied into a project's `.devin/`.

- `devin plugins install` of this repository, of `#plugins/base`, and `--local`; that `requiredPlugins: ["./plugins/base"]` resolves from the root manifest
- That a plugin's `hooks.json` is read in the unwrapped form, that the hook gets `DEVIN_PLUGIN_ROOT`, `CLAUDE_PLUGIN_ROOT` or `PLUGIN_ROOT`, and that `additionalContext` reaches the first turn
- That the always-on rule is still in the context after a compaction, and whether it reaches a subagent
- That the Stop hook's `systemMessage` is shown to the user (Devin parses the key; the docs do not say what it does with it)
- The name the `skill` tool and `run_subagent` take for a plugin's skill and agent (`base:<name>` is what the documents write)
- That `permissions.allow` in a plugin skill's frontmatter is honoured, and that the model names in `agents/*.md` exist for the account
- That a background command that exits wakes the agent (the watch of `babysit`, the heartbeat of `autonomous-run.md`)
- Anything in a cloud session. Two gaps are known: nothing a session can read says it is a cloud session, so `shipping.md` and `babysit` leave that to the agent; and if `gh` writes as Devin's bot account there, a reply the plugin posted is not from a trusted author, so the thread never reads as answered (`scripts/lib/unresolved-threads.jq`)

`docs/verify-in-devin.md` is the procedure: one step per line above, with what to expect and which file to fix when it does not hold. When one of these is settled in a session, fix the document that assumed it and remove the line here.

## Commands

```bash
# Lint (CI enforces both)
find plugins -name '*.sh' -print0 | xargs -0 -r shellcheck
python3 -m compileall -q plugins

# Every test. Each is offline: gh and git are stubs or throwaway repositories
for test in plugins/*/skills/*/scripts/test-*.sh plugins/*/scripts/test-*.sh; do bash "$test"; done

# What Devin itself reads. Run where the plugin is installed, or in a project
# whose .devin/ holds a copy of skills/, agents/ and rules/
devin skills list && devin rules list && devin doctor
```

`scripts/test-session-start.sh` holds the hook and what the entry and the playbooks must never lose (the stop line, the owner check before a merge, the gate before a PR, every path a document points at). `scripts/test-skill-frontmatter.sh` holds the keys and tool names Devin reads. A new `test-*.sh` under `plugins/*/scripts/` or `plugins/*/skills/*/scripts/` is picked up by CI without a change.

## Development

- A merge to `main` is the release; `version` in the manifest is descriptive. `devin plugins update base` fetches it, and `devin plugins install --local ./plugins/base` links the working tree while authoring
- Branch names, commits and PRs follow `plugins/base/skills/mode/playbooks/opening-a-pr.md`. The commit scope is the plugin name: `feat(base): …`
- A change that comes from the upstream plugin is applied by hand: the files share a layout, not a history. Record the upstream commit in the PR
- Scripts: `#!/usr/bin/env bash`, `set -euo pipefail` in executables only, quoted variables, `readonly` constants. Python is stdlib only
- Anything ported or adapted from another project records its source, license and derived paths in `THIRD_PARTY_NOTICES.md`

## GitHub comment attribution

Every comment posted to GitHub from this plugin starts with `[from Devin]`, or opens with a shields.io badge that names `Devin`, so reviewers can tell an agent's comment from the user's own. `reply-to-review-threads.sh` and `post-pr-review.sh` prepend the marker idempotently; a pull request artifact opens with the `Devin | generated` badge line, which `publish-artifact.sh` requires.
