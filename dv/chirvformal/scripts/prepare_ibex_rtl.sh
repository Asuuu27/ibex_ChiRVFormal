#!/usr/bin/env bash
# Prepare non-intrusive formal-build RTL copies under dv/chirvformal/build/rtl_patched/.
#
# Why this exists (keeping upstream rtl/ 100% untouched):
#   Upstream rtl/ibex_top.sv:719 writes:
#     logic unused_scramble_inputs = scramble_key_valid_i & ...;
#   In IEEE 1800 SystemVerilog, a declaration initializer (`logic x = expr;`) is
#   evaluated at time-0 initialization rather than as a continuous assignment.
#   Strict yosys-slang rejects reading non-constant input ports during design
#   initialization ("reading net state during design initialization unsupported").
#   Splitting it into `logic unused_scramble_inputs; assign unused_scramble_inputs = ...;`
#   preserves 100% identical hardware semantics while keeping rtl/ completely clean.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../../.." && pwd)"

SRC_FILE="${REPO_ROOT}/rtl/ibex_top.sv"
OUT_DIR="${REPO_ROOT}/dv/chirvformal/build/rtl_patched"
DST_FILE="${OUT_DIR}/ibex_top.sv"

mkdir -p "${OUT_DIR}"

if ! grep -q "logic unused_scramble_inputs = " "${SRC_FILE}"; then
  # If upstream already fixed line 719, copy verbatim.
  cp "${SRC_FILE}" "${DST_FILE}"
  echo "[prepare_ibex_rtl] Upstream ibex_top.sv already uses assign; copied verbatim to ${DST_FILE}"
else
  sed 's/logic unused_scramble_inputs = /logic unused_scramble_inputs;\n    assign unused_scramble_inputs = /' \
    "${SRC_FILE}" > "${DST_FILE}"
  echo "[prepare_ibex_rtl] Patched non-intrusive copy written to ${DST_FILE}"
  echo "[prepare_ibex_rtl] Diff against upstream rtl/ibex_top.sv:"
  diff -u "${SRC_FILE}" "${DST_FILE}" || true
fi
