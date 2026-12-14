#!/usr/bin/env bash
set -euo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd -P)
LUA=${LUA:-$(command -v lua5.4 || command -v lua)}
"$LUA" "$REPO/tests/voice_state.lua" "$REPO"
