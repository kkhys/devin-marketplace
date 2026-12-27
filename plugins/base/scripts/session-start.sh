#!/usr/bin/env bash
set -euo pipefail

# SessionStart hook: tell the session where the mode directory is.
#
# The entry itself is rules/mode.md, an always-on rule, so it is in the
# context on every surface and needs no hook. What a rule cannot know is the
# absolute path the plugin was installed at, and every playbook is read by
# that path.
#
# The path goes out twice. As additionalContext, the one form Devin documents
# for putting a SessionStart hook's text into the context. And into a file at
# a fixed place, because the context line is not always there when it is
# needed: SessionStart fires on startup and resume only, never after a
# compaction, and in a cloud session the hook runs in the background and its
# context arrives a turn late. The rule names the file as the fallback.
#
# A missing mode directory must not cost the user the session: report on
# stderr and exit 1, which Devin logs without blocking.
#
# The last line, when present, counts the entries playbooks/reflect.md has
# appended to the reflect log. The log is a local file a schedule in the cloud
# cannot read, so this hook is what prompts the summary.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
# MODE_DIR is the test seam.
readonly MODE_DIR="${MODE_DIR:-${SCRIPT_DIR}/../skills/mode}"
readonly STATE_DIR="${XDG_STATE_HOME:-${HOME:-}/.local/state}/base-mode-devin"
# Starting values: remind at this many entries, or once the last summary is
# this many days old and at least one entry is waiting.
readonly REFLECT_MAX_ENTRIES=10
readonly REFLECT_MAX_DAYS=7

fail() {
  echo "[session-start.sh] $*; the session does not know where the playbooks are" >&2
  exit 1
}

# Prints the reminder line or nothing. An unreadable log or date is no reminder,
# never a failed hook.
reflect_reminder() {
  local log="${STATE_DIR}/reflect.md" count last cutoff
  [[ -r "${log}" ]] || return 0
  count="$(grep -c '^- ' "${log}" || true)"
  ((count > 0)) || return 0
  if ((count < REFLECT_MAX_ENTRIES)); then
    last="$(head -n 1 "${STATE_DIR}/last-summary" 2> /dev/null || true)"
    # Never summarized: the oldest entry starts the clock. Entries are appended,
    # so the first dated line is the oldest.
    [[ "${last}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] \
      || last="$(grep -m 1 -oE '^- [0-9]{4}-[0-9]{2}-[0-9]{2}' "${log}" | cut -c 3- || true)"
    [[ -n "${last}" ]] || return 0
    # BSD date first (macOS), then GNU date (CI).
    cutoff="$(date -v-"${REFLECT_MAX_DAYS}"d +%F 2> /dev/null \
      || date -d "${REFLECT_MAX_DAYS} days ago" +%F 2> /dev/null)" || return 0
    [[ ! "${last}" > "${cutoff}" ]] || return 0
  fi
  printf '\nreflect の記録が %s 件あります。' "${count}"
}

# A path may hold a quote or a backslash; nothing else in the text needs more
# than these four.
json_escape() {
  local text="$1"
  text="${text//\\/\\\\}"
  text="${text//\"/\\\"}"
  text="${text//$'\n'/\\n}"
  text="${text//$'\t'/\\t}"
  printf '%s' "${text}"
}

[[ -r "${MODE_DIR}/rules.md" ]] || fail "cannot read ${MODE_DIR}/rules.md"
mode_dir="$(cd -- "${MODE_DIR}" && pwd)"

# The pointer is the fallback, not the hook's reason to exist: a state
# directory that cannot be written still leaves the context line.
write_pointer() {
  local pointer
  mkdir -p "${STATE_DIR}" 2> /dev/null || return 1
  pointer="$(mktemp "${STATE_DIR}/mode-dir.XXXXXX" 2> /dev/null)" || return 1
  printf '%s\n' "${mode_dir}" > "${pointer}" && mv -f "${pointer}" "${STATE_DIR}/mode-dir"
}
write_pointer || echo "[session-start.sh] cannot write ${STATE_DIR}/mode-dir" >&2

context="mode のディレクトリ: ${mode_dir}$(reflect_reminder || true)"
printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' \
  "$(json_escape "${context}")"
