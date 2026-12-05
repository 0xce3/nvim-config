#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
export HOME="$fixture/home"
export XDG_CONFIG_HOME="$HOME/.config"
mkdir -p "$HOME" "$fixture/project with spaces" "$fixture/other" "$fixture/*"

git config --global --add safe.directory "$fixture/other"
sh "$repo_root/bin/nvim-safe-directory" "$fixture/project with spaces"
sh "$repo_root/bin/nvim-safe-directory" "$fixture/project with spaces"
mapfile -t entries < <(git config --global --get-all safe.directory)
[[ ${#entries[@]} == 2 ]]
[[ "${entries[0]}" == "$fixture/other" ]]
[[ "${entries[1]}" == "$fixture/project with spaces" ]]
if sh "$repo_root/bin/nvim-safe-directory" / 2>/dev/null; then exit 1; fi
if sh "$repo_root/bin/nvim-safe-directory" "$fixture/*" 2>/dev/null; then exit 1; fi
if sh "$repo_root/bin/nvim-safe-directory" "$fixture/missing" 2>/dev/null; then exit 1; fi
