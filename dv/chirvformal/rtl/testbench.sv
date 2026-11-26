// Formal verification top-level connecting Ibex (`ibex_chirv_wrapper`)
// with ChiRVFormal's generated `ActionChecker` and Stage 2 instruction assumptions.

module testbench #(
  parameter bit STRICT_OBI = 1'b1
) (
  input logic        clock,
  input logic        reset,

  // Symbolic instruction bus inputs explored freely by SMT solver
  input logic        instr_gnt_i,
  input logic        instr_rvalid_i,
  input logic [31:0] instr_rdata_i
);

  // ---------------------------------------------------------------------------
  // 1. Reset sequence assumption: reset == 1 on cycle 0 only, then 0 forever.
  //    Uses standard SV `initial` flop (compatible with both yosys-slang & sby).
  // ---------------------------------------------------------------------------
`ifdef CHIRV_FORMAL
  logic f_init_done = 1'b0;
  always_ff @(posedge clock) begin
    f_init_done <= 1'b1;
  end

  always_comb begin
    assume (reset == !f_init_done);
  end
`endif

  // ---------------------------------------------------------------------------
  // 2. Interconnect wires (marked `keep` so they appear cleanly in VCD traces)
  // ---------------------------------------------------------------------------
  (* keep *) logic        instr_req_o;
  (* keep *) logic [31:0] instr_addr_o;

  (* keep *) logic        commit_valid;
  (* keep *) logic        commit_excp;
  (* keep *) logic [31:0] commit_inst;
  (* keep *) logic [31:0] commit_pc;
  (* keep *) logic [31:0] commit_npc;

  (* keep *) logic [ 4:0] writeback_rs1Addr;
  (* keep *) logic [ 4:0] writeback_rs2Addr;
  (* keep *) logic [31:0] writeback_rs1Data;
  (* keep *) logic [31:0] writeback_rs2Data;
  (* keep *) logic [ 4:0] writeback_rdAddr;
  (* keep *) logic [31:0] writeback_rdData;
  (* keep *) logic        writeback_csrWr;
  (* keep *) logic [11:0] writeback_csrAddr;
  (* keep *) logic [31:0] writeback_csrNdata;

  // ---------------------------------------------------------------------------
  // 3. DUT Wrapper (Ibex minimal RV32I + OBI protocol assumptions)
  // ---------------------------------------------------------------------------
  ibex_chirv_wrapper #(
    .StrictObi(STRICT_OBI)
  ) u_dut (
    .clock             (clock),
    .reset             (reset),
    .instr_gnt_i       (instr_gnt_i),
    .instr_rvalid_i    (instr_rvalid_i),
    .instr_rdata_i     (instr_rdata_i),
    .instr_req_o       (instr_req_o),
    .instr_addr_o      (instr_addr_o),
    .commit_valid      (commit_valid),
    .commit_excp       (commit_excp),
    .commit_inst       (commit_inst),
    .commit_pc         (commit_pc),
    .commit_npc        (commit_npc),
    .writeback_rs1Addr (writeback_rs1Addr),
    .writeback_rs2Addr (writeback_rs2Addr),
    .writeback_rs1Data (writeback_rs1Data),
    .writeback_rs2Data (writeback_rs2Data),
    .writeback_rdAddr  (writeback_rdAddr),
    .writeback_rdData  (writeback_rdData),
    .writeback_csrWr   (writeback_csrWr),
    .writeback_csrAddr (writeback_csrAddr),
    .writeback_csrNdata(writeback_csrNdata)
  );

  // ---------------------------------------------------------------------------
  // 4. ChiRVFormal Reference Checker (`ActionChecker` -> 9 formal assertions)
  // ---------------------------------------------------------------------------
  ActionChecker u_spec (
    .clock             (clock),
    .reset             (reset),
    .commit_valid      (commit_valid),
    .commit_excp       (commit_excp),
    .commit_inst       (commit_inst),
    .commit_pc         (commit_pc),
    .commit_npc        (commit_npc),
    .writeback_rs1Addr (writeback_rs1Addr),
    .writeback_rs2Addr (writeback_rs2Addr),
    .writeback_rs1Data (writeback_rs1Data),
    .writeback_rs2Data (writeback_rs2Data),
    .writeback_rdAddr  (writeback_rdAddr),
    .writeback_rdData  (writeback_rdData),
    .writeback_csrWr   (writeback_csrWr),
    .writeback_csrAddr (writeback_csrAddr),
    .writeback_csrNdata(writeback_csrNdata)
  );

  // ---------------------------------------------------------------------------
  // 5. Stage 2 Instruction Subset Assumptions
  // ---------------------------------------------------------------------------
  ibex_inst_assume u_inst_assume (
    .reset(reset),
    .valid(commit_valid),
    .inst (commit_inst)
  );

  // ---------------------------------------------------------------------------
  // 6. Anti-vacuity Cover Properties (verify instructions actually retire!)
  // ---------------------------------------------------------------------------
`ifdef CHIRV_FORMAL
  logic [3:0] commit_cnt_q = 4'd0;
  always_ff @(posedge clock) begin
    if (reset) begin
      commit_cnt_q <= 4'd0;
    end else if (commit_valid && (commit_cnt_q != 4'hF)) begin
      commit_cnt_q <= commit_cnt_q + 4'd1;
    end
  end

  always_ff @(posedge clock) begin
    if (!reset) begin
      // Cover 1: At least one instruction retires cleanly
      cover (commit_valid);
      // Cover 2: Non-zero register writeback from non-zero rs1 (proves multi-inst dataflow!)
      cover (commit_valid && (writeback_rs1Addr != 5'd0) && (writeback_rs1Data != 32'd0) &&
             (writeback_rdAddr != 5'd0) && (writeback_rdData != 32'd0));
      // Cover 3: At least 3 instructions retired in sequence
      cover (commit_valid && (commit_cnt_q >= 4'd2));
`ifdef INST_SUBSET_RV32I_ALU_CTRL
      // Cover 4: Control-flow redirect (taken branch or jump)
      cover (commit_valid && (commit_npc != (commit_pc + 32'd4)));
      // Cover 5: Halfword-aligned target (IALIGN=16 under fakeExtensions:["C"])
      cover (commit_valid && (commit_npc[1:0] == 2'b10));
`endif
    end
  end
`endif

endmodule
