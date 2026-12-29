#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
rokit_bin="${ROKIT_BIN:-${HOME}/.rokit/bin}"

if [[ -d "$rokit_bin" ]]; then
	export PATH="$rokit_bin:$PATH"
fi

cd "$project_root"

for tool in stylua selene lune rojo; do
	if ! command -v "$tool" >/dev/null 2>&1; then
		printf 'error: %s is not installed or not on PATH; run `rokit install` first\n' "$tool" >&2
		exit 1
	fi
done

printf '%s\n' 'Checking formatting with StyLua...'
stylua --check src tests

printf '%s\n' 'Linting with Selene...'
selene src tests

printf '%s\n' 'Running Lune tests...'
test_count=0
for test_file in tests/*.luau; do
	[[ -f "$test_file" ]] || continue
	lune run "$test_file"
	test_count=$((test_count + 1))
done
if [[ "$test_count" -eq 0 ]]; then
	printf '%s\n' 'error: no Lune tests found in tests/*.luau' >&2
	exit 1
fi

printf '%s\n' 'Building the Rojo project...'
build_file="$(mktemp "${TMPDIR:-/tmp}/pac-man-roblox-check.XXXXXX.rbxlx")"
trap 'rm -f "$build_file"' EXIT
rojo build default.project.json --output "$build_file"

printf '%s\n' 'All checks passed.'
