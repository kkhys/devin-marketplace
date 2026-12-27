#!/usr/bin/env bash

json_escape() {
  local text="$1" code octal char escaped
  text="${text//\\/\\\\}"
  text="${text//\"/\\\"}"
  text="${text//$'\n'/\\n}"
  text="${text//$'\t'/\\t}"
  if [[ "${text}" == *[[:cntrl:]]* ]]; then
    for code in {1..31} 127; do
      printf -v octal '%03o' "${code}"
      printf -v char '%b' "\\0${octal}"
      printf -v escaped '\\u%04x' "${code}"
      text="${text//"${char}"/${escaped}}"
    done
  fi
  printf '%s' "${text}"
}
