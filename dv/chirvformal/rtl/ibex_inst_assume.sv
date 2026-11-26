// Instruction subset assumptions for Ibex × ChiRVFormal Stage 2 (RV32I MVP).
//
// Keeps `ChiRVFormal/` submodule untouched while allowing instant switching
// between instruction subsets via compile-time macros:
//   -DINST_SUBSET_ADDI           : ADDI only (first minimal smoke loop)
//   -DINST_SUBSET_RV32I_ALU      : LUI, AUIPC, OP-IMM, OP, FENCE (no branches/jumps)
//   -DINST_SUBSET_RV32I_ALU_CTRL : Above + JAL, JALR, B-type branches (full Stage 2)
//
// Applied on committed instructions (`valid && !reset`) so it handles unaligned
// 32-bit fetches cleanly and excludes 16-bit RVC, Load/Store, ECALL/EBREAK, CSR,
// and illegal instructions until Stages 3 and 4.

module ibex_inst_assume (
  input logic        reset,
  input logic        valid,
  input logic [31:0] inst
);

  logic [6:0] opcode;
  logic [2:0] funct3;
  logic [6:0] funct7;

  assign opcode = inst[6:0];
  assign funct3 = inst[14:12];
  assign funct7 = inst[31:25];

  // Individual RV32I instruction-group decoders (matching ChiRVFormal IBase.scala)
  logic is_addi;
  logic is_lui;
  logic is_auipc;
  logic is_op_imm;
  logic is_op;
  logic is_fence;
  logic is_jal;
  logic is_jalr;
  logic is_branch;

  assign is_addi  = (opcode == 7'b0010011) && (funct3 == 3'b000);
  assign is_lui   = (opcode == 7'b0110111);
  assign is_auipc = (opcode == 7'b0010111);

  assign is_op_imm = (opcode == 7'b0010011) && (
      (funct3 == 3'b000) ||                                     // ADDI
      (funct3 == 3'b010) ||                                     // SLTI
      (funct3 == 3'b011) ||                                     // SLTIU
      (funct3 == 3'b100) ||                                     // XORI
      (funct3 == 3'b110) ||                                     // ORI
      (funct3 == 3'b111) ||                                     // ANDI
      ((funct3 == 3'b001) && (funct7 == 7'b0000000)) ||         // SLLI
      ((funct3 == 3'b101) && (funct7 == 7'b0000000)) ||         // SRLI
      ((funct3 == 3'b101) && (funct7 == 7'b0100000))            // SRAI
  );

  assign is_op = (opcode == 7'b0110011) && (
      ((funct7 == 7'b0000000) && (
          (funct3 == 3'b000) || // ADD
          (funct3 == 3'b001) || // SLL
          (funct3 == 3'b010) || // SLT
          (funct3 == 3'b011) || // SLTU
          (funct3 == 3'b100) || // XOR
          (funct3 == 3'b101) || // SRL
          (funct3 == 3'b110) || // OR
          (funct3 == 3'b111)    // AND
      )) ||
      ((funct7 == 7'b0100000) && (
          (funct3 == 3'b000) || // SUB
          (funct3 == 3'b101)    // SRA
      ))
  );

  assign is_fence  = (opcode == 7'b0001111) && (funct3 == 3'b000);
  assign is_jal    = (opcode == 7'b1101111);
  assign is_jalr   = (opcode == 7'b1100111) && (funct3 == 3'b000);
  assign is_branch = (opcode == 7'b1100011) && (
      (funct3 == 3'b000) || // BEQ
      (funct3 == 3'b001) || // BNE
      (funct3 == 3'b100) || // BLT
      (funct3 == 3'b101) || // BGE
      (funct3 == 3'b110) || // BLTU
      (funct3 == 3'b111)    // BGEU
  );

  logic allowed_inst;

`ifdef INST_SUBSET_ADDI
  assign allowed_inst = is_addi;
`elsif INST_SUBSET_RV32I_ALU
  assign allowed_inst = is_lui || is_auipc || is_op_imm || is_op || is_fence;
`elsif INST_SUBSET_RV32I_ALU_CTRL
  assign allowed_inst = is_lui || is_auipc || is_op_imm || is_op || is_fence ||
                        is_jal || is_jalr || is_branch;
`else
  // Default to minimal ADDI subset if no macro is specified
  assign allowed_inst = is_addi;
`endif

`ifdef CHIRV_FORMAL
  always_comb begin
    if (!reset && valid) begin
      assume (allowed_inst);
    end
  end
`endif

endmodule
