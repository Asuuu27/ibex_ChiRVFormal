// Ibex × ChiRVFormal Stage 2 Wrapper (Minimal 2-stage RV32I configuration).
//
// Responsibilities:
//   1. Instantiate minimal RV32I `ibex_top` (`WritebackStage=0`, `RV32MNone`,
//      `RV32BNone`, `ICache=0`, `PMPEnable=0`, `SecureIbex=0`, `BranchTargetALU=0`).
//   2. Tie off non-Stage-2 interfaces (CHERIoT, IRQ, Debug, Data bus, Scrambling).
//   3. Enforce legal OBI instruction-bus protocol assumptions on `instr_gnt_i`
//      and `instr_rvalid_i` (strict 1-cycle mode by default; relaxable via
//      `StrictObi = 0`).
//   4. Map Ibex `rvfi_*` commit ports directly to ChiRVFormal `ActionChecker`
//      `commit_*` and `writeback_*` ports.

module ibex_chirv_wrapper import ibex_pkg::*; #(
  parameter bit          StrictObi = 1'b1,
  parameter logic [31:0] BootAddr  = 32'h8000_0000
) (
  input  logic        clock,
  input  logic        reset,

  // Symbolic instruction memory responses (driven by solver in testbench)
  input  logic        instr_gnt_i,
  input  logic        instr_rvalid_i,
  input  logic [31:0] instr_rdata_i,

  // Exposed instruction request observability (for debugging / cover)
  output logic        instr_req_o,
  output logic [31:0] instr_addr_o,

  // ChiRVFormal ActionChecker `commit` bundle
  output logic        commit_valid,
  output logic        commit_excp,
  output logic [31:0] commit_inst,
  output logic [31:0] commit_pc,
  output logic [31:0] commit_npc,

  // ChiRVFormal ActionChecker `writeback` bundle
  output logic [ 4:0] writeback_rs1Addr,
  output logic [ 4:0] writeback_rs2Addr,
  output logic [31:0] writeback_rs1Data,
  output logic [31:0] writeback_rs2Data,
  output logic [ 4:0] writeback_rdAddr,
  output logic [31:0] writeback_rdData,
  output logic        writeback_csrWr,
  output logic [11:0] writeback_csrAddr,
  output logic [31:0] writeback_csrNdata
);

  logic rst_ni;
  assign rst_ni = ~reset;

  // ---------------------------------------------------------------------------
  // 1. Minimal RV32I ibex_top instantiation (-DRVFI)
  // ---------------------------------------------------------------------------
  logic        rvfi_valid;
  logic [63:0] rvfi_order;
  logic [31:0] rvfi_insn;
  logic        rvfi_trap;
  logic        rvfi_halt;
  logic        rvfi_intr;
  logic [ 1:0] rvfi_mode;
  logic [ 1:0] rvfi_ixl;
  logic [ 4:0] rvfi_rs1_addr;
  logic [ 4:0] rvfi_rs2_addr;
  logic [31:0] rvfi_rs1_rdata;
  logic [31:0] rvfi_rs2_rdata;
  logic [ 4:0] rvfi_rd_addr;
  logic [31:0] rvfi_rd_wdata;
  logic [31:0] rvfi_pc_rdata;
  logic [31:0] rvfi_pc_wdata;

  // Unused outputs sunk cleanly
  logic        data_req_o;
  logic        data_we_o;
  logic [ 3:0] data_be_o;
  logic [31:0] data_addr_o;
  logic [31:0] data_wdata_o;
  logic [ 6:0] data_wdata_intg_o;
  logic        data_tag_o;

  ibex_top #(
    .BaseIsa        (ibex_pkg::BaseIsaRV32I),
    .PMPEnable      (1'b0),
    .RV32E          (1'b0),
    .RV32M          (ibex_pkg::RV32MNone),
    .RV32B          (ibex_pkg::RV32BNone),
    .RV32ZC         (ibex_pkg::RV32Zca),
    .RegFile        (ibex_pkg::RegFileFF),
    .BranchTargetALU(1'b0),
    .WritebackStage (1'b0),
    .ICache         (1'b0),
    .ICacheECC      (1'b0),
    .BranchPredictor(1'b0),
    .DbgTriggerEn   (1'b0),
    .SecureIbex     (1'b0),
    .ICacheScramble (1'b0)
  ) u_ibex_top (
    .clk_i (clock),
    .rst_ni(rst_ni),

    // Bypass clock gating in single-clock formal mode
    .test_en_i            (1'b1),
    .ram_cfg_icache_tag_i ('0),
    .ram_cfg_icache_tag_o (),
    .ram_cfg_icache_data_i('0),
    .ram_cfg_icache_data_o(),

    // Disable CHERIoT; fix boot address (256-byte aligned -> first PC = BootAddr + 0x80)
    .cheriot_enable_i     (IbexMuBiOff),
    .hart_id_i            (32'd0),
    .boot_addr_i          (BootAddr),
    .trvk_heap_base_addr_i(32'd0),

    // Instruction memory interface (OBI)
    .instr_req_o       (instr_req_o),
    .instr_gnt_i       (instr_gnt_i),
    .instr_rvalid_i    (instr_rvalid_i),
    .instr_addr_o      (instr_addr_o),
    .instr_rdata_i     (instr_rdata_i),
    .instr_rdata_intg_i(7'd0),
    .instr_err_i       (1'b0),

    // Data memory interface (inactive in Stage 2; Load/Store excluded)
    .data_req_o       (data_req_o),
    .data_gnt_i       (1'b0),
    .data_rvalid_i    (1'b0),
    .data_we_o        (data_we_o),
    .data_be_o        (data_be_o),
    .data_addr_o      (data_addr_o),
    .data_wdata_o     (data_wdata_o),
    .data_wdata_intg_o(data_wdata_intg_o),
    .data_tag_o       (data_tag_o),
    .data_rdata_i     (32'd0),
    .data_rdata_intg_i(7'd0),
    .data_tag_i       (1'b0),
    .data_err_i       (1'b0),

    // TRVK interface (inactive when BaseIsa == BaseIsaRV32I)
    .trvk_revbm_req_o       (),
    .trvk_revbm_gnt_i       (1'b0),
    .trvk_revbm_rvalid_i    (1'b0),
    .trvk_revbm_addr_o      (),
    .trvk_revbm_rdata_i     (32'd0),
    .trvk_revbm_rdata_intg_i(7'd0),
    .trvk_revbm_err_i       (1'b0),

    // Interrupts disabled in Stage 2
    .irq_software_i(1'b0),
    .irq_timer_i   (1'b0),
    .irq_external_i(1'b0),
    .irq_fast_i    (15'd0),
    .irq_nm_i      (1'b0),

    // Scrambling interface (ICacheScramble == 0)
    .scramble_key_valid_i(1'b0),
    .scramble_key_i      ('0),
    .scramble_nonce_i    ('0),
    .scramble_req_o      (),

    // Debug interface disabled in Stage 2
    .debug_req_i        (1'b0),
    .crash_dump_o       (),
    .double_fault_seen_o(),

    // RVFI outputs
    .rvfi_valid                  (rvfi_valid),
    .rvfi_order                  (rvfi_order),
    .rvfi_insn                   (rvfi_insn),
    .rvfi_trap                   (rvfi_trap),
    .rvfi_halt                   (rvfi_halt),
    .rvfi_intr                   (rvfi_intr),
    .rvfi_mode                   (rvfi_mode),
    .rvfi_ixl                    (rvfi_ixl),
    .rvfi_rs1_addr               (rvfi_rs1_addr),
    .rvfi_rs2_addr               (rvfi_rs2_addr),
    .rvfi_rs3_addr               (),
    .rvfi_rs1_rdata              (rvfi_rs1_rdata),
    .rvfi_rs2_rdata              (rvfi_rs2_rdata),
    .rvfi_rs3_rdata              (),
    .rvfi_rs1_rcap               (),
    .rvfi_rs2_rcap               (),
    .rvfi_rd_wcap                (),
    .rvfi_rd_addr                (rvfi_rd_addr),
    .rvfi_rd_wdata               (rvfi_rd_wdata),
    .rvfi_pc_rdata               (rvfi_pc_rdata),
    .rvfi_pc_wdata               (rvfi_pc_wdata),
    .rvfi_mem_addr               (),
    .rvfi_mem_rmask              (),
    .rvfi_mem_wmask              (),
    .rvfi_mem_rdata              (),
    .rvfi_mem_wdata              (),
    .rvfi_mem_is_cap             (),
    .rvfi_mem_rcap               (),
    .rvfi_mem_wcap               (),
    .rvfi_ext_pre_mip            (),
    .rvfi_ext_post_mip           (),
    .rvfi_ext_nmi                (),
    .rvfi_ext_nmi_int            (),
    .rvfi_ext_debug_req          (),
    .rvfi_ext_debug_mode         (),
    .rvfi_ext_rf_wr_suppress     (),
    .rvfi_ext_mcycle             (),
    .rvfi_ext_mhpmcounters       (),
    .rvfi_ext_mhpmcountersh      (),
    .rvfi_ext_ic_scr_key_valid   (),
    .rvfi_ext_irq_valid          (),
    .rvfi_ext_expanded_insn_valid(),
    .rvfi_ext_expanded_insn      (),
    .rvfi_ext_expanded_insn_last (),

    // CPU control signals
    .fetch_enable_i          (IbexMuBiOn),
    .mcounteren_writable_i   (IbexMuBiOn),
    .alert_minor_o           (),
    .alert_major_internal_o  (),
    .alert_major_bus_o       (),
    .core_sleep_o            (),
    .scan_rst_ni             (1'b1),
    .lockstep_cmp_en_o       (),
    .data_req_shadow_o       (),
    .data_we_shadow_o        (),
    .data_be_shadow_o        (),
    .data_addr_shadow_o      (),
    .data_wdata_shadow_o     (),
    .data_wdata_intg_shadow_o(),
    .instr_req_shadow_o      (),
    .instr_addr_shadow_o     ()
  );

  // ---------------------------------------------------------------------------
  // 2. OBI Instruction Bus Protocol Tracker & Formal Assumptions
  //    (Aligned with Ibex OBI spec & dv/formal/check/protocol/mem.sv)
  // ---------------------------------------------------------------------------
  logic [3:0] instr_outstanding_q;
  logic [3:0] instr_outstanding_d;

  assign instr_outstanding_d = instr_outstanding_q
                             + {3'd0, instr_req_o && instr_gnt_i}
                             - {3'd0, instr_rvalid_i};

  always_ff @(posedge clock or negedge rst_ni) begin
    if (!rst_ni) begin
      instr_outstanding_q <= 4'd0;
    end else begin
      instr_outstanding_q <= instr_outstanding_d;
    end
  end

`ifdef CHIRV_FORMAL
  always_comb begin
    if (!reset) begin
      // Base OBI safety rules:
      //   1. Grant may only be asserted when a request is active.
      if (!instr_req_o) assume (!instr_gnt_i);
      //   2. Response may only arrive strictly after a previously granted request.
      if (instr_outstanding_q == 4'd0) assume (!instr_rvalid_i);

      // Optional strict 1-cycle response mode (faster initial BMC, cleaner traces)
      if (StrictObi) begin
        assume (instr_gnt_i == instr_req_o);
        assume (instr_rvalid_i == (instr_outstanding_q != 4'd0));
      end
    end
  end
`endif

  // ---------------------------------------------------------------------------
  // 3. RVFI -> ChiRVFormal ActionChecker Signal Mapping
  //    With WritebackStage=0, RVFI_STAGES=1 and ActionChecker checks combinational
  //    spec on the same posedge clock when commit_valid == 1.
  // ---------------------------------------------------------------------------
  assign commit_valid = rvfi_valid;
  assign commit_excp  = rvfi_trap;
  assign commit_inst  = rvfi_insn;
  assign commit_pc    = rvfi_pc_rdata;
  assign commit_npc   = rvfi_pc_wdata;

  assign writeback_rs1Addr  = rvfi_rs1_addr;
  assign writeback_rs2Addr  = rvfi_rs2_addr;
  assign writeback_rs1Data  = rvfi_rs1_rdata;
  assign writeback_rs2Data  = rvfi_rs2_rdata;
  assign writeback_rdAddr   = rvfi_rd_addr;
  assign writeback_rdData   = rvfi_rd_wdata;
  assign writeback_csrWr    = 1'b0;
  assign writeback_csrAddr  = 12'd0;
  assign writeback_csrNdata = 32'd0;

endmodule
