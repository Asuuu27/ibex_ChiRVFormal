#!/usr/bin/env bash
# Generate SystemVerilog checker or instruction assumption modules via ChiRVFormal (sv-core).
#
# Usage:
#   ./dv/chirvformal/scripts/gen_checker.sh [config.json] [model] [out_dir]
#
# Defaults:
#   config.json : dv/chirvformal/config/rv32i_min.json
#   model       : action   (supported by sv-core: action | assume)
#   out_dir     : dv/chirvformal/generated/<config_stem>

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../../.." && pwd)"

CONFIG_REL="${1:-dv/chirvformal/config/rv32i_min.json}"
MODEL="${2:-action}"

if [[ "${CONFIG_REL}" = /* ]]; then
  CONFIG_PATH="${CONFIG_REL}"
else
  CONFIG_PATH="${REPO_ROOT}/${CONFIG_REL}"
fi

CONFIG_STEM="$(basename "${CONFIG_PATH}" .json)"
OUT_REL="${3:-dv/chirvformal/generated/${CONFIG_STEM}}"
if [[ "${OUT_REL}" = /* ]]; then
  OUT_DIR="${OUT_REL}"
else
  OUT_DIR="${REPO_ROOT}/${OUT_REL}"
fi

if [[ ! -f "${CONFIG_PATH}" ]]; then
  echo "ERROR: Config file not found: ${CONFIG_PATH}" >&2
  exit 1
fi

# Build inside a native Linux ext4 cache (without .git) to:
#   1. Avoid sbt-git/JGit failing on Windows git-worktree .git absolute paths under WSL2.
#   2. Keep the ChiRVFormal submodule completely clean (no target/ artifacts inside the repo).
#   3. Avoid slow cross-filesystem 9P compile I/O on /mnt/*.
CACHE_SRC="${XDG_CACHE_HOME:-$HOME/.cache}/ibex-chirvformal/ChiRVFormal"
mkdir -p "${CACHE_SRC}" "${OUT_DIR}"

if command -v rsync >/dev/null 2>&1; then
  rsync -a --delete \
    --exclude='.git' \
    --exclude='target' \
    --exclude='project/target' \
    --exclude='project/project' \
    --exclude='sv-core/target' \
    "${REPO_ROOT}/ChiRVFormal/" "${CACHE_SRC}/"
else
  rm -rf "${CACHE_SRC}/src" "${CACHE_SRC}/sv-core/src" "${CACHE_SRC}/project" "${CACHE_SRC}/build.sbt"
  cp -a "${REPO_ROOT}/ChiRVFormal/build.sbt" "${CACHE_SRC}/"
  cp -a "${REPO_ROOT}/ChiRVFormal/project" "${CACHE_SRC}/"
  cp -a "${REPO_ROOT}/ChiRVFormal/src" "${CACHE_SRC}/"
  mkdir -p "${CACHE_SRC}/sv-core"
  cp -a "${REPO_ROOT}/ChiRVFormal/sv-core/src" "${CACHE_SRC}/sv-core/"
fi

echo "[gen_checker] config : ${CONFIG_PATH}"
echo "[gen_checker] model  : ${MODEL}"
echo "[gen_checker] output : ${OUT_DIR}"

(
  cd "${CACHE_SRC}"
  sbt --batch "svcore/runMain svcore.Main -c ${CONFIG_PATH} -m ${MODEL} -t ${OUT_DIR}"
)

echo "[gen_checker] Done. Generated files:"
ls -lh "${OUT_DIR}"
