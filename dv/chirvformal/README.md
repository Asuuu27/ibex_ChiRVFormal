# Ibex Formal Verification with ChiRVFormal

This directory contains the engineering deliverables for integrating [ChiRVFormal](../../ChiRVFormal) into the [Ibex](../../) RISC-V processor for ISA conformance formal verification.

## Directory Layout

```text
dv/chirvformal/
├── README.md        # Engineering documentation and verification matrix
├── config/          # ChiRVFormal JSON configurations (RVConfig presets)
├── rtl/             # Integration wrappers, formal testbenches, and assumptions
├── sby/             # SymbiYosys (.sby) task definitions
├── scripts/         # Reproducible build & verification helper scripts
├── generated/       # (git-ignored) SystemVerilog emitted by ChiRVFormal sv-core
└── build/           # (git-ignored) SymbiYosys outputs, SMT2/BTOR2, VCD traces
```

## Environment Requirements (WSL2 / Linux)

- **ChiRVFormal generator (`sv-core`)**: OpenJDK 17 LTS + `sbt` (Chisel 3.6.0 uses its built-in Scala FIRRTL compiler; no external `firtool` needed)
- **Formal verification toolchain**: `yosys` (with `slang` plugin `read_slang`), `sby` (SymbiYosys), `yosys-smtbmc`, SMT/BTOR solvers (`boolector` / `bitwuzla` / `z3` / `pono`)
- **Waveform viewer**: `surfer` or `gtkwave`

## Quick Start

Run inside WSL2 from the repository root:

```bash
# 1. Generate minimal RV32I ActionChecker.sv from config/rv32i_min.json
./dv/chirvformal/scripts/gen_checker.sh

# 2. (Stage 1) Run non-intrusive Ibex RTL prep + yosys-slang elaboration checks
./dv/chirvformal/scripts/check_ibex_slang.sh

# 3. (Stage 2) Run anti-vacuity cover + BMC proofs via SymbiYosys (smtbmc bitwuzla)
./dv/chirvformal/scripts/run_sby.sh rv32i_min cover_addi bmc_addi
./dv/chirvformal/scripts/run_sby.sh rv32i_min cover_alu_ctrl bmc_alu_ctrl bmc_alu_ctrl_relax
```

> **Non-intrusive RTL compatibility notes**:
> - Upstream `rtl/ibex_top.sv:719` uses a SystemVerilog declaration initializer (`logic unused_scramble_inputs = ...`) referencing non-constant input ports, which strict `yosys-slang` rejects. To keep `rtl/` 100% unmodified, `scripts/prepare_ibex_rtl.sh` emits a patched copy under git-ignored `build/rtl_patched/ibex_top.sv`.
> - For single-clock formal runs (`scripts/ibex_formal.f`), `rtl/prim_clock_gating_formal.sv` provides a transparent clock-gate replacement (`clk_o = clk_i`, paired with `test_en_i = 1'b1`) eliminating the single `$dlatch` inside `ibex_top`.
> - Custom formal assertions/assumptions are guarded by `-DCHIRV_FORMAL` (avoiding collision with Ibex's internal `` `ifdef FORMAL `` macro in `rtl/ibex_icache.sv`).

## Verification Roadmap & Status

| Stage | Scope | Ibex Config | ChiRVFormal Config | Status |
| :--- | :--- | :--- | :--- | :--- |
| Stage 1 | Toolchain bring-up (`sv-core` + `yosys-slang`/`sby`) | Minimal RV32I (`RV32MNone`, `RV32BNone`, `RV32Zca`, `RegFileFF`) | `ActionChecker` (`rv32i_min.json`, `CheckNPC`) | Done |
| Stage 2 | MVP: 28 RV32I ALU & Control-Flow insns + relaxed OBI + 3 RTL bug mutations | 2-stage (`WritebackStage=0`), no M/B/ICache/PMP, `RV32Zca` | `ActionChecker` (`fakeExtensions:["C"]`, `CheckNPC`) + `ibex_inst_assume.sv` + `bitwuzla` | Done |
| Stage 3 | RV32I Load/Store verification (`CheckMem`) | 2-stage LSU + RVFI | `CheckMem` | Next |
| Stage 4 | Extensions (`M`/`C`/`B`), `Zicsr`, Privileged (`CheckCSRs`) | Progressive enablement | `CheckCSRs` + `Privileged` | Pending |
| Stage 5 | `StateCheck` exploration & benchmark comparison | Full verified matrix | `CheckerWithState` vs `ActionCheck` | Pending |
