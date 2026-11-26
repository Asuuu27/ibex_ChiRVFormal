#!/usr/bin/env bash
# Unified SymbiYosys runner for Ibex × ChiRVFormal.
#
# Usage:
#   ./dv/chirvformal/scripts/run_sby.sh <sby-name> [task-name ...]
# Examples:
#   ./dv/chirvformal/scripts/run_sby.sh rv32i_min cover_addi
#   ./dv/chirvformal/scripts/run_sby.sh rv32i_min bmc_addi
#   ./dv/chirvformal/scripts/run_sby.sh rv32i_min cover_addi bmc_addi

set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <sby-name> [task-name ...]" >&2
  echo "Example: $0 rv32i_min cover_addi" >&2
  exit 2
fi

SBY_NAME="$1"
shift

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHIRV_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
SBY_FILE="${CHIRV_DIR}/sby/${SBY_NAME}.sby"
BUILD_DIR="${CHIRV_DIR}/build"
CHECKER_SV="${CHIRV_DIR}/generated/${SBY_NAME}/ActionChecker.sv"

if [[ ! -f "${SBY_FILE}" ]]; then
  echo "[run_sby] ERROR: SBY config not found: ${SBY_FILE}" >&2
  exit 1
fi

echo "=== [1/3] Ensuring non-intrusive patched Ibex RTL is ready ==="
"${SCRIPT_DIR}/prepare_ibex_rtl.sh"

echo "=== [2/3] Checking generated ActionChecker.sv ==="
if [[ ! -f "${CHECKER_SV}" ]]; then
  echo "[run_sby] ActionChecker.sv not found, generating via gen_checker.sh..."
  "${SCRIPT_DIR}/gen_checker.sh" "${CHIRV_DIR}/config/${SBY_NAME}.json" "${CHIRV_DIR}/generated/${SBY_NAME}"
else
  echo "[run_sby] Found: ${CHECKER_SV}"
fi

echo "=== [3/3] Running SymbiYosys: ${SBY_NAME}.sby $* ==="
mkdir -p "${BUILD_DIR}"

if [[ $# -eq 0 ]]; then
  (cd "${CHIRV_DIR}/sby" && sby -d "${BUILD_DIR}/sby_${SBY_NAME}" -f "${SBY_FILE}")
else
  for task in "$@"; do
    echo ""
    echo ">>> Task: ${task} (workdir: ${BUILD_DIR}/sby_${SBY_NAME}_${task})"
    (cd "${CHIRV_DIR}/sby" && sby -d "${BUILD_DIR}/sby_${SBY_NAME}_${task}" -f "${SBY_FILE}" "${task}")
  done
fi
