// Formal-friendly transparent clock gating replacement for `prim_clock_gating`.
// Replaces `vendor/lowrisc_ip/ip/prim_generic/rtl/prim_clock_gating.sv` in formal builds
// to eliminate the single `$dlatch` and derived gated clock (`en_latch & clk_i`) inside
// `ibex_top`, keeping the netlist purely single-clock synchronous for Yosys `smtbmc`.
//
// Valid whenever `test_en_i == 1'b1` (sleep/WFI clock gating bypassed).

module prim_clock_gating #(
  parameter bit NoFpgaGate    = 1'b0,
  parameter bit FpgaBufGlobal = 1'b1
) (
  input  logic clk_i,
  input  logic en_i,
  input  logic test_en_i,
  output logic clk_o
);

  logic unused_signals;
  assign unused_signals = en_i ^ test_en_i;

  assign clk_o = clk_i;

endmodule
