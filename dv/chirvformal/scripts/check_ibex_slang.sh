#!/usr/bin/env bash
# Stage 1 smoke check:
#   1. Prepare non-intrusive patched ibex_top.sv under dv/chirvformal/build/rtl_patched/
#   2. Parse & elaborate minimal RV32I ibex_top.sv (-DRVFI) via `yosys -m slang`
#      and save full log to dv/chirvformal/build/ibex_min_yosys.log
#   3. Verify generated ActionChecker.sv via `yosys -m slang` (-DSYNTHESIS)
#      and save full log to dv/chirvformal/build/action_checker_yosys.log

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../../.." && pwd)"
BUILD_DIR="${REPO_ROOT}/dv/chirvformal/build"
CHECKER_SV="${REPO_ROOT}/dv/chirvformal/generated/rv32i_min/ActionChecker.sv"

mkdir -p "${BUILD_DIR}"

echo "=== [1/3] Preparing non-intrusive Ibex RTL copy ==="
"${SCRIPT_DIR}/prepare_ibex_rtl.sh"

echo ""
echo "=== [2/3] Parsing & elaborating minimal RV32I ibex_top (-DRVFI) via yosys -m slang ==="
IBEX_LOG="${BUILD_DIR}/ibex_min_yosys.log"
(
  cd "${REPO_ROOT}"
  yosys -m slang -p "
    read_slang --top ibex_top --single-unit \
      -DRVFI -DSYNTHESIS -DYOSYS \
      -GBaseIsa=ibex_pkg::BaseIsaRV32I \
      -GRV32M=ibex_pkg::RV32MNone \
      -GRV32B=ibex_pkg::RV32BNone \
      -GRV32ZC=ibex_pkg::RV32Zca \
      -GRegFile=ibex_pkg::RegFileFF \
      -GWritebackStage=0 \
      -GICache=0 \
      -GPMPEnable=0 \
      -GSecureIbex=0 \
      -GBranchTargetALU=0 \
      -GBranchPredictor=0 \
      -GDbgTriggerEn=0 \
      -F dv/chirvformal/scripts/ibex_rtl.f;
    prep -top ibex_top;
    stat;
    dump ibex_top/t:\$dlatch;
    select -list ibex_top/w:rvfi_*
  "
) > "${IBEX_LOG}" 2>&1

echo "[check_ibex_slang] Full Ibex log saved to: ${IBEX_LOG}"
echo "[check_ibex_slang] Key Ibex summary:"
grep -E "Found and reported|ports$|cells$|\\\$mul|\\\$dlatch|\\\$aldff|\\\$dff|End of script" "${IBEX_LOG}" | tail -n 12
echo "[check_ibex_slang] Latch cell(s) in ibex_top (source & signal):"
grep -B 1 -A 6 'cell \$dlatch' "${IBEX_LOG}" || true
echo "[check_ibex_slang] Exposed rvfi_* wire count: $(grep -c '^ibex_top/rvfi_' "${IBEX_LOG}")"

echo ""
echo "=== [3/3] Verifying generated ActionChecker.sv via yosys -m slang ==="
if [[ ! -f "${CHECKER_SV}" ]]; then
  echo "[check_ibex_slang] ActionChecker.sv not found, generating via gen_checker.sh..."
  "${SCRIPT_DIR}/gen_checker.sh"
fi

CHECKER_LOG="${BUILD_DIR}/action_checker_yosys.log"
yosys -m slang -p "
  read_slang -DSYNTHESIS --top ActionChecker ${CHECKER_SV};
  prep -top ActionChecker;
  stat
" > "${CHECKER_LOG}" 2>&1

echo "[check_ibex_slang] Full ActionChecker log saved to: ${CHECKER_LOG}"
echo "[check_ibex_slang] Key ActionChecker summary:"
grep -E "Found and reported|ports$|cells$|\\\$check|End of script" "${CHECKER_LOG}" | tail -n 10

echo ""
echo "[check_ibex_slang] ALL STAGE 1 CHECKS PASSED!"
