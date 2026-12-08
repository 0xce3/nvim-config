#!/usr/bin/env bash
set -euo pipefail

launcher="$(cd "$(dirname "$0")/.." && pwd)/bin/nvim"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
origin="$tmp/origin"
export HOME="$tmp/home" NVIM_NO_TMUX=1 NVIM_REAL_BIN="$tmp/editor"
unset NVIM_WRAPPER_BYPASS NVIM_LAUNCHER_SNAPSHOT
mkdir -p "$HOME/.config" "$tmp/project"
printf '#!/usr/bin/env bash\nprintf "editor started\\n"\n' > "$NVIM_REAL_BIN"
chmod +x "$NVIM_REAL_BIN"
git init -q -b main "$origin"
git -C "$origin" config user.email launcher-test@example.invalid
git -C "$origin" config user.name 'Launcher Test'
mkdir "$origin/bin"
cp "$launcher" "$origin/bin/nvim"
git -C "$origin" add bin/nvim
git -C "$origin" commit -qm initial
config="$HOME/.config/nvim"
git clone -q "$origin" "$config"
initial="$(git -C "$config" rev-parse HEAD)"
sed -i '2a printf "updated launcher\\n" >&2' "$origin/bin/nvim"
git -C "$origin" commit -qam 'launcher update'

cd "$tmp/project"
start() {
  printf '%s\n' "$1" | timeout 10 script -qec '"$HOME/.config/nvim/bin/nvim" .' /dev/null
}
output="$(start n)"
[[ "$output" == *'Apply updates?'* && "$output" == *'editor started'* ]]
[[ "$(git -C "$config" rev-parse HEAD)" == "$initial" ]]

output="$("$config/bin/nvim" . </dev/null 2>&1)"
[[ "$output" == 'editor started' ]]
[[ "$(git -C "$config" rev-parse HEAD)" == "$initial" ]]

touch "$config/local-change"
output="$(start y)"
[[ "$output" == *'has local changes'* && "$output" != *'Apply updates?'* ]]
[[ -f "$config/local-change" ]]
rm "$config/local-change"

output="$(start y)"
[[ "$output" == *'Apply updates?'* && "$output" == *'updated launcher'* && "$output" == *'editor started'* ]]
[[ "$(git -C "$config" rev-parse HEAD)" == "$(git -C "$origin" rev-parse HEAD)" ]]
