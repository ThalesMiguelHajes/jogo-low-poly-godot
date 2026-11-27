#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
logs=$(mktemp -d)
host_pid=
cleanup() {
	if [[ -n "$host_pid" ]]; then
		kill "$host_pid" 2>/dev/null || true
		wait "$host_pid" 2>/dev/null || true
	fi
	rm -rf "$logs"
}
trap cleanup EXIT
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$logs/cache}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$logs/data}"
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$logs/config}"
mkdir -p "$XDG_CACHE_HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"
port="${STEEL_TEST_PORT:-17043}"
script="${1:-tests/network.gd}"
timeout 25s godot --headless --path . --script "$script" -- host "$port" > "$logs/host" 2>&1 &
host_pid=$!
for (( attempt=0; attempt<100; attempt++ )); do
	if grep -qx HOST_READY "$logs/host" || ! kill -0 "$host_pid" 2>/dev/null; then
		break
	fi
	sleep 0.05
done
client_status=1
if grep -qx HOST_READY "$logs/host"; then
	client_status=0
	timeout 25s godot --headless --path . --script "$script" -- client "$port" > "$logs/client" 2>&1 || client_status=$?
fi
host_status=0
wait "$host_pid" || host_status=$?
host_pid=
cat "$logs/host"
if [[ -f "$logs/client" ]]; then
	cat "$logs/client"
fi
[[ "$client_status" == 0 && "$host_status" == 0 ]]
grep -qx HOST_PASS "$logs/host"
grep -qx CLIENT_PASS "$logs/client"
! grep -E 'ERROR:|WARNING:' "$logs/host" "$logs/client"
