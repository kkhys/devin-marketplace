# Devin Marketplace

> A personal Devin plugin marketplace: the `base` harness of [kkhys/claude-code-marketplace](https://github.com/kkhys/claude-code-marketplace), ported to Devin

## Plugins

| Plugin | Description |
|---|---|
| `base` | An always-on entry rule that routes a request in words to its playbooks (investigation, bug fix, feature, refactoring, branch, commit and PR creation, reviewing a PR through to the submitted verdict, stacked PRs, merging Renovate PRs in kkhys-owned repositories, shipping, writing a skill, reflect) and to six tool skills: `babysit` (watch a PR, diagnose a failed CI run), `fix-review` (review comments, from reading to resolving), `post-review` (a pending review on GitHub), `conflicts` (merge and rebase conflicts), `pr-qa` (a PR's manual test, recorded on the PR) and `illustrate` (a one-picture explainer on a PR). With the principles and tools the playbooks read, five subagents, one table of what differs between private and work repositories, a SessionStart hook that tells the session where the playbooks are, and a Stop hook that cleans up merged branches |

## Installation

The repository root is a meta-plugin that requires `base`, so installing the repository installs it. The Devin CLI needs a login for every `devin plugins` command.

```shell
devin plugins install kkhys/devin-marketplace

# or the plugin alone
devin plugins install kkhys/devin-marketplace#plugins/base
```

A merge to `main` is the release: there is no version to bump. `devin plugins update base` fetches it.

## Where it works

The plugin is written for local Devin: the Devin CLI and Devin Desktop. In a cloud session the entry rule and the skills load, but the subagents do not (Devin loads a plugin's subagents locally only), and the playbooks assume a `gh` that is logged in.

## Development

```bash
# Link the working tree as the installed plugin (edits apply to the next session)
devin plugins install --local ./plugins/base

find plugins -name '*.sh' -print0 | xargs -0 -r shellcheck
python3 -m compileall -q plugins
for test in plugins/*/skills/*/scripts/test-*.sh plugins/*/scripts/test-*.sh; do bash "$test"; done
```

The same checks run in CI via `.github/workflows/validate.yml`.

See [AGENTS.md](./AGENTS.md) for the layout, how Devin differs from Claude Code, and what has not been verified in a Devin session yet. [docs/verify-in-devin.md](./docs/verify-in-devin.md) is the procedure for verifying it.

## License

This marketplace and its included plugins are intended for personal use.

Some `base` skills are adapted from [mattpocock/skills](https://github.com/mattpocock/skills) (MIT), [openai/codex](https://github.com/openai/codex) (Apache-2.0), [dietrichgebert/ponytail](https://github.com/dietrichgebert/ponytail) (MIT) and [backnotprop/pstack](https://github.com/backnotprop/pstack) (MIT) — see [THIRD_PARTY_NOTICES.md](./THIRD_PARTY_NOTICES.md).
