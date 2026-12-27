# Attribution for everything posted to GitHub from this marketplace, so
# reviewers can tell an agent's comment from the user's own.
#
# jq module: load with `jq -L <lib dir> 'include "attribution"; ...'`.

def own_name: "Devin";

# Claude Code signs the same way under its own name, and the same user runs
# both on one PR: a thread either of them answered is answered.
# The first name is written out, not taken from own_name: jq 1.8.2 aborts
# ("Unknown function type") when a module that includes this one calls a
# function here that calls another function here.
def answering_agents: ["Devin", "Claude Code"];

def marker: "[from \(own_name)]";

# Prefix a body with the marker unless it already starts with it. Null and
# empty bodies become the bare marker so a review summary is never posted
# blank.
def attribute:
  if . == null or . == "" then marker
  elif startswith(marker) then .
  else "\(marker) \(.)" end;
