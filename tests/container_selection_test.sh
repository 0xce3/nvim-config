#!/usr/bin/env bash
set -euo pipefail

launcher="$(cd "$(dirname "$0")/.." && pwd)/bin/nvim-dev"
source <(sed -n '/^choose_container() {$/,/^}$/p; /^find_devcontainer_container() {$/,/^}$/p' "$launcher")

project_containers() { printf 'first\timage\tExited\nsecond\timage\tUp\n'; }
fzf() {
  local row
  IFS= read -r row
  printf '%s\n' "$row"
  return "${fzf_status:-0}"
}

[[ "$(find_devcontainer_container)" == first ]]
fzf_status=130
status=0
selected="$(find_devcontainer_container)" || status=$?
[[ "$status" == 130 && -z "$selected" ]]
