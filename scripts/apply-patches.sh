#!/usr/bin/env bash
# Source from build.sh to keep PATCHES for the build manifest, or run with a clean checkout.
set -euo pipefail
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  ROOT="$(cd "$(dirname "$0")/.." && pwd)"
  SRC="${1:?usage: bash scripts/apply-patches.sh <upstream checkout>}"
fi
shopt -s nullglob
PATCHES=("$ROOT"/patches/*.patch)
# Codex 0.178.0 includes this test dependency upstream. Keep the patch for older tags.
if ! awk '
  /^\[/ { in_dev = ($0 == "[dev-dependencies]") }
  in_dev && /^futures[[:space:]]*=/ && /"async-await"/ { found = 1 }
  END { exit !found }
' "$SRC/codex-rs/code-mode-runtime/Cargo.toml"; then
  PATCHES+=("$ROOT/patches/compat/0026-code-mode-runtime-futures-async-await-test-feature.patch")
fi
# Upstream unified Unix PTY launches in 0.176. Select by source layout for backports.
if grep -Fxq 'async fn spawn_process_unix(' "$SRC/codex-rs/utils/pty/src/pty.rs"; then
  PATCHES+=("$ROOT/patches/compat/0025-pty-unix.patch")
else
  PATCHES+=("$ROOT/patches/compat/0025-pty-preserving-fds.patch")
fi
# Codex 0.172.0 moved the permission profile into a prepared launch request.
if grep -Fxq '    launch: SandboxExecRequest,' "$SRC/codex-rs/core/src/sandboxing/mod.rs"; then
  PATCHES+=("$ROOT/patches/compat/0025-android-network-policy-from-prepared-launch.patch")
fi
for p in "${PATCHES[@]}"; do
  git -C "$SRC" apply --check "$p" || { echo "build: patch does not apply: $(basename "$p")" >&2; exit 1; }
  git -C "$SRC" apply "$p"
  echo "applied $(basename "$p")"
done
