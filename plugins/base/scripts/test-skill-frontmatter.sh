#!/usr/bin/env bash
set -euo pipefail

# The user never types a skill's name, so a description is the only thing that
# fires a skill, and a wrong key fails without any error. Devin drops what it
# does not know in silence: a Claude Code tool name in allowed-tools is gone, a
# when_to_use is never shown to the model, an agent key Devin does not support
# is ignored with a warning only `devin doctor` prints.

TEST_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly TEST_DIR
readonly PLUGIN_DIR="${TEST_DIR}/.."
readonly SKILLS_DIR="${PLUGIN_DIR}/skills"
readonly AGENTS_DIR="${PLUGIN_DIR}/agents"
readonly RULES_DIR="${PLUGIN_DIR}/rules"
readonly MANIFEST="${PLUGIN_DIR}/.devin-plugin/plugin.json"
# The Agent Skills specification's limit for a description.
readonly MAX_DESCRIPTION_CHARS=1024
readonly SKILL_KEYS='name description argument-hint model subagent agent allowed-tools permissions triggers'
readonly AGENT_KEYS='name description model allowed-tools tools max-nesting'
readonly TOOL_NAMES='read edit write grep glob exec skill'
# Names Devin already uses for its own skills and profiles.
readonly BUILTIN_NAMES='devin-cli declarative-repo-setup upload-secrets implement plan triage review subagent_explore subagent_general'

pass_count=0
fail_count=0

check() {
  local name="$1" expected="$2" actual="$3"
  if [[ "${expected}" == "${actual}" ]]; then
    pass_count=$((pass_count + 1))
    echo "ok   ${name}"
  else
    fail_count=$((fail_count + 1))
    echo "FAIL ${name}"
    echo "  expected: ${expected}"
    echo "  actual:   ${actual}"
  fi
}

frontmatter() {
  awk 'NR == 1 && /^---$/ { on = 1; next } on && /^---$/ { exit } on' "$1"
}

scalar() {
  awk -v key="$2" '
    found && /^  / { sub(/^ +/, ""); value = value (value == "" ? "" : " ") $0; next }
    found { exit }
    index($0, key ":") == 1 {
      found = 1
      value = substr($0, length(key) + 2)
      sub(/^ +/, "", value)
      if (value == ">-" || value == ">" || value == "|") value = ""
    }
    END { print value }
  ' <<< "$1"
}

list() {
  awk -v key="$2" '
    found && /^  - / { sub(/^  - /, ""); print; next }
    found { exit }
    $0 == key ":" { found = 1 }
  ' <<< "$1"
}

top_level_keys() {
  grep -oE '^[A-Za-z_-]+:' <<< "$1" | tr -d ':'
}

# Prints the items of $2 that are not words of $1.
not_among() {
  local allowed=" $1 " item
  while read -r item; do
    [[ -z "${item}" || "${allowed}" == *" ${item} "* ]] || echo "${item}"
  done <<< "$2"
}

utf16_length() {
  python3 -c 'import sys; print(len(sys.stdin.buffer.read().decode("utf-8").rstrip("\n").encode("utf-16-le")) // 2)'
}

check 'the manifest names the plugin base' 'base' "$(jq -r .name "${MANIFEST}")"
# Devin reads agents from agents/ and rules from rules/ at the plugin root by
# itself; a manifest key for either would only be a second place to get wrong.
check 'the manifest leaves skills, rules, hooks and agents to their default places' \
  '' "$(jq -r 'keys[] | select(. == "skills" or . == "rules" or . == "hooks" or . == "agents")' "${MANIFEST}")"

skill_count=0
for file in "${SKILLS_DIR}"/*/SKILL.md; do
  skill_count=$((skill_count + 1))
  dir="$(basename "$(dirname "${file}")")"
  front="$(frontmatter "${file}")"
  name="$(scalar "${front}" name)"
  description="$(scalar "${front}" description)"

  check "${dir}: the name is the directory" "${dir}" "${name}"
  check "${dir}: the name is one or two lowercase words" \
    'yes' "$([[ "${name}" =~ ^[a-z]+(-[a-z]+)?$ ]] && echo yes || echo no)"
  check "${dir}: the name does not open with an -ing word" \
    'no' "$([[ "${name%%-*}" == *ing ]] && echo yes || echo no)"
  check "${dir}: the name is not one Devin uses" \
    'no' "$(grep -qw -- "${name}" <<< "${BUILTIN_NAMES}" && echo yes || echo no)"
  check "${dir}: a description is there" \
    'yes' "$([[ -n "${description}" ]] && echo yes || echo no)"
  chars="$(printf '%s' "${description}" | utf16_length)"
  check "${dir}: the description fits ${MAX_DESCRIPTION_CHARS} characters (is ${chars})" \
    'yes' "$( ((chars <= MAX_DESCRIPTION_CHARS)) && echo yes || echo no)"

  check "${dir}: every key is one Devin reads" '' "$(not_among "${SKILL_KEYS}" "$(top_level_keys "${front}")")"
  # A model in a skill is a role; a role that needs its own model is an agent.
  check "${dir}: no model, subagent or agent key" \
    '' "$(grep -E '^(model|subagent|agent):' <<< "${front}" || true)"
  # The entry's table calls these skills, so the model has to reach them.
  check "${dir}: the model can invoke it" '' "$(grep -E '^triggers:' <<< "${front}" || true)"
  check "${dir}: allowed-tools is a YAML block list of Devin tool names" \
    '' "$(grep -E '^allowed-tools:[[:space:]]*[^[:space:]]' <<< "${front}" || true)$(not_among "${TOOL_NAMES}" "$(list "${front}" allowed-tools)")"
  # exec in allowed-tools approves every command; commands are approved by
  # prefix under permissions.allow.
  check "${dir}: allowed-tools pre-approves no unrestricted shell" \
    '' "$(list "${front}" allowed-tools | grep -x 'exec' || true)"
  check "${dir}: every permission is an Exec prefix" \
    '' "$(awk '/^permissions:/ { on = 1; next } on && /^[^ ]/ { on = 0 } on && /^    - /' <<< "${front}" | grep -vE '^    - Exec\([a-z0-9][a-zA-Z0-9 ._-]*\)$' || true)"
  # Devin substitutes $ARGUMENTS and nothing else, and runs no command while
  # it loads a skill.
  # shellcheck disable=SC2016  # a regex, not an expansion
  check "${dir}: the body uses no substitution Devin does not make" \
    '' "$(grep -nE '\$\{CLAUDE_[A-Z_]+\}|^!`|[^`]!`[a-z]' "${file}" || true)"
done
check 'there are skills to check' 'yes' "$( ((skill_count >= 5)) && echo yes || echo no)"
check 'no document of the plugin uses a Claude Code substitution' \
  '' "$(grep -rlE --include='*.md' '\$\{CLAUDE_[A-Z_]+\}' "${SKILLS_DIR}" "${AGENTS_DIR}" "${RULES_DIR}" || true)"

agent_count=0
for file in "${AGENTS_DIR}"/*.md; do
  agent_count=$((agent_count + 1))
  front="$(frontmatter "${file}")"
  name="$(scalar "${front}" name)"

  check "${name}: the agent's name is its file" "$(basename "${file}" .md)" "${name}"
  check "${name}: a description is there" \
    'yes' "$([[ -n "$(scalar "${front}" description)" ]] && echo yes || echo no)"
  # maxTurns, effort, isolation and skills are ignored, so a definition that
  # carries one promises a limit nobody enforces.
  check "${name}: every key is one Devin reads" '' "$(not_among "${AGENT_KEYS}" "$(top_level_keys "${front}")")"
  check "${name}: allowed-tools is a YAML block list of Devin tool names" \
    '' "$(grep -E '^(allowed-tools|tools):[[:space:]]*[^[:space:]]' <<< "${front}" || true)$(not_among "${TOOL_NAMES}" "$(list "${front}" allowed-tools)")"
  check "${name}: the name is not one Devin uses" \
    'no' "$(grep -qw -- "${name}" <<< "${BUILTIN_NAMES}" && echo yes || echo no)"
done
check 'there are agents to check' 'yes' "$( ((agent_count >= 5)) && echo yes || echo no)"

tools_of() {
  list "$(frontmatter "${AGENTS_DIR}/$1.md")" allowed-tools | sort | tr '\n' ' ' | sed 's/ $//'
}
check 'the comment reviewer can read and edit, and has no shell' 'edit glob grep read' "$(tools_of comment-reviewer)"
check 'the verifier can run a change and cannot edit it' 'exec glob grep read skill' "$(tools_of verifier)"
check 'the QA recorder lists its tools' 'edit exec glob grep read skill write' "$(tools_of qa-recorder)"

# run_subagent takes a profile, never a model: the only way to another model
# is an agent that pins one.
models="$(for file in "${AGENTS_DIR}"/*.md; do
  model="$(scalar "$(frontmatter "${file}")" model)"
  [[ -z "${model}" ]] || echo "$(basename "${file}" .md)=${model}"
done | tr '\n' ' ' | sed 's/ $//')"
check 'the verifier and the two outsiders pin a model, and nobody else does' \
  'yes' "$([[ "${models}" =~ ^outsider-a=[a-z0-9-]+\ outsider-b=[a-z0-9-]+\ verifier=[a-z0-9-]+$ ]] && echo yes || echo no)"
check 'the two outsiders are on different models' \
  'no' "$([[ "$(scalar "$(frontmatter "${AGENTS_DIR}/outsider-a.md")" model)" == "$(scalar "$(frontmatter "${AGENTS_DIR}/outsider-b.md")" model)" ]] && echo yes || echo no)"

rule_count=0
for file in "${RULES_DIR}"/*.md; do
  rule_count=$((rule_count + 1))
  check "$(basename "${file}"): the rule says when it reaches the agent" \
    '1' "$(frontmatter "${file}" | grep -cE '^trigger: (always_on|glob|model_decision|manual)$' || true)"
done
check 'there is a rule to check' 'yes' "$( ((rule_count >= 1)) && echo yes || echo no)"

echo
echo "${pass_count} passed, ${fail_count} failed"
[[ "${fail_count}" -eq 0 ]]
