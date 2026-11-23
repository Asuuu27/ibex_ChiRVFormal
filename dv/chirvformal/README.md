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

- **ChiRVFormal generator (`sv-core`)**: JDK + `sbt`
- **Formal verification toolchain**: `yosys` (with `slang` plugin `read_slang` or `sv2v`), `sby` (SymbiYosys), `yosys-smtbmc`, SMT/BTOR solvers (`boolector` / `bitwuzla` / `z3` / `pono`)
- **Waveform viewer**: `surfer` or `gtkwave`

## Verification Roadmap & Status

| Stage | Scope | Ibex Config | ChiRVFormal Config | Status |
| :--- | :--- | :--- | :--- | :--- |
| Stage 1 | Toolchain bring-up (`sv-core` + `yosys-slang`/`sby`) | Minimal RV32I | `ActionChecker` (no mem/CSR) | Pending |
| Stage 2 | MVP: RV32I ALU & Control-Flow + `cover` + bug injection | 2-stage, no M/C/B/ICache/PMP | `ActionChecker` + `InstAssume` | Pending |
| Stage 3 | RV32I Load/Store verification (`CheckMem`) | 2-stage LSU + RVFI | `CheckMem` | Pending |
| Stage 4 | Extensions (`M`/`C`/`B`), `Zicsr`, Privileged (`CheckCSRs`) | Progressive enablement | `CheckCSRs` + `Privileged` | Pending |
| Stage 5 | `StateCheck` exploration & benchmark comparison | Full verified matrix | `CheckerWithState` vs `ActionCheck` | Pending |
