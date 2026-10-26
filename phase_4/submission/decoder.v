`default_nettype none

// Remember to instantiate the imm in this module

module decoder (
    // Input instruction word.
    input  wire [31:0] i_inst,
    // Asserted if the instruction was decoded as a legal instruction. It is
    // important that the decoder not accept any illegal instruction
    // encodings as this could lead to undefined behavior in the processor
    // which is a safety hazard.
    output wire        o_legal,
    // Indicates that the instruction is an ebreak and should halt execution.
    output wire        o_halt,
    // First source register address.
    // For instructions that do not use a source register, this is effectively
    // a don't care because reading unused registers does not have any side
    // effects (and we don't care about power usage, really).
    output wire [ 4:0] o_rs1,
    // Second source register address.
    // Similarly to o_rs1, this is a don't care for instructions that do not
    // read a (second) source register.
    output wire [ 4:0] o_rs2,
    // Destination register address.
    // For instructions that do not write to a register, this must be set to
    // x0 so the value is discarded. This avoids the need for a separate write
    // enable since discard behavior must be present anyway.
    output wire [ 4:0] o_rd,
    // 32-bit immediate value, decoded from the instruction word. For R-type
    // instructions that do not use an immediate, this is a don't care.
    output wire [31:0] o_immediate,
    // Selects whether the first operand for the ALU is fed by the first
    // register source (rs1) or the current pc.
    // When asserted, the second operand is the immediate.
    output wire        o_op1_sel,
    // Selects whether the second operand for the ALU is fed by the second
    // register source (rs2) or the immediate.
    // When asserted, the second operand is the immediate.
    output wire        o_op2_sel,
    // Major opsel for the ALU. See ALU documentation for the encoding.
    output wire [ 2:0] o_alu_opsel,
    // Minor opsel flags for the ALU. See ALU documentation for the encoding.
    output wire        o_alu_sub,
    output wire        o_alu_unsigned,
    output wire        o_alu_arith,
    // If asserted, the instruction is a branch instruction and the PC should
    // be updated to the target address if the branch condition is met.
    output wire        o_branch,
    // If asserted, the instruction is a jump instruction and the PC should
    // be updated to the target address unconditionally.
    output wire        o_jump,
    // When asserted, the branch comparator checks for equality. When not
    // asserted, it checks for less than [unsigned].
    output wire        o_branch_equal,
    // When asserted, the branch comparator treats the less than comparison
    // operands as unsigned. This is only used when `!o_branch_equal`.
    output wire        o_branch_unsigned,
    // When asserted, the branch condition is inverted.
    // Equality -> inequality, less than -> greater than or equal.
    output wire        o_branch_invert,
    // When asserted, the instruction will load from memory.
    output wire        o_dmem_ren,
    // When asserted, the instruction will store to memory.
    output wire        o_dmem_wen,
    // This 2-bit mask selects which LSBs of the memory address should be
    // checked for alignment. This is because byte and half-word accesses need
    // only be 1-byte and 2-byte aligned, respectively.
    output wire [ 1:0] o_dmem_align,
    // These 3 bits select the size of the memory access.
    // They are effectively one-hot encoded.
    output wire        o_dmem_memb,
    output wire        o_dmem_memh,
    output wire        o_dmem_memw,
    // If asserted, the (byte or half-word) memory access is unsigned and the
    // load should be zero-extended to 32 bits instead of sign-extended.
    output wire        o_dmem_memu,
    // Selects the data to write to the destination register, one-hot.
    // [0] = ALU result
    // [1] = immediate
    // [2] = PC + 4
    // [3] = memory
    output wire [ 3:0] o_rd_sel,
    // If asserted, the PC jumps to the target address calculated by the ALU
    // rather than directly to the PC + immediate. This is used for JALR.
    output wire        o_pc_sel
);
    // Your implementation goes under here
    // ------------------------------------

    // Instruction field extraction.
    wire [6:0] opcode = i_inst[6:0];
    wire [4:0] rd_f   = i_inst[11:7];
    wire [2:0] funct3 = i_inst[14:12];
    wire [4:0] rs1_f  = i_inst[19:15];
    wire [4:0] rs2_f  = i_inst[24:20];
    wire [6:0] funct7 = i_inst[31:25];

    // Opcode encodings.
    localparam [6:0] OPC_LUI    = 7'b0110111;
    localparam [6:0] OPC_AUIPC  = 7'b0010111;
    localparam [6:0] OPC_JAL    = 7'b1101111;
    localparam [6:0] OPC_JALR   = 7'b1100111;
    localparam [6:0] OPC_BRANCH = 7'b1100011;
    localparam [6:0] OPC_LOAD   = 7'b0000011;
    localparam [6:0] OPC_STORE  = 7'b0100011;
    localparam [6:0] OPC_OPIMM  = 7'b0010011;
    localparam [6:0] OPC_OP     = 7'b0110011;

    // One-hot instruction formats fed to the immediate generator.
    localparam [5:0] FMT_R = 6'b000001;
    localparam [5:0] FMT_I = 6'b000010;
    localparam [5:0] FMT_S = 6'b000100;
    localparam [5:0] FMT_B = 6'b001000;
    localparam [5:0] FMT_U = 6'b010000;
    localparam [5:0] FMT_J = 6'b100000;

    // ebreak is the single legal SYSTEM encoding; ecall and everything
    // else under this opcode (CSR ops, etc.) are illegal in this decoder.
    wire is_ebreak = (i_inst == 32'h00100073);

    // Per-opcode legality checks.
    wire legal_lui    = (opcode == OPC_LUI);
    wire legal_auipc  = (opcode == OPC_AUIPC);
    wire legal_jal    = (opcode == OPC_JAL);
    wire legal_jalr   = (opcode == OPC_JALR) && (funct3 == 3'b000);
    wire legal_branch = (opcode == OPC_BRANCH) &&
                         (funct3 != 3'b010) && (funct3 != 3'b011);
    wire legal_load   = (opcode == OPC_LOAD) &&
                         (funct3 != 3'b011) && (funct3 != 3'b110) && (funct3 != 3'b111);
    wire legal_store  = (opcode == OPC_STORE) &&
                         (funct3 == 3'b000 || funct3 == 3'b001 || funct3 == 3'b010);

    wire legal_opimm_basic = (opcode == OPC_OPIMM) &&
                              (funct3 == 3'b000 || funct3 == 3'b010 || funct3 == 3'b011 ||
                               funct3 == 3'b100 || funct3 == 3'b110 || funct3 == 3'b111);
    wire legal_opimm_slli  = (opcode == OPC_OPIMM) && (funct3 == 3'b001) &&
                              (funct7 == 7'b0000000);
    wire legal_opimm_srxi  = (opcode == OPC_OPIMM) && (funct3 == 3'b101) &&
                              (funct7 == 7'b0000000 || funct7 == 7'b0100000);
    wire legal_opimm = legal_opimm_basic || legal_opimm_slli || legal_opimm_srxi;

    wire legal_op_addsub = (opcode == OPC_OP) && (funct3 == 3'b000) &&
                            (funct7 == 7'b0000000 || funct7 == 7'b0100000);
    wire legal_op_srxl   = (opcode == OPC_OP) && (funct3 == 3'b101) &&
                            (funct7 == 7'b0000000 || funct7 == 7'b0100000);
    wire legal_op_other  = (opcode == OPC_OP) &&
                            (funct3 == 3'b001 || funct3 == 3'b010 || funct3 == 3'b011 ||
                             funct3 == 3'b100 || funct3 == 3'b110 || funct3 == 3'b111) &&
                            (funct7 == 7'b0000000);
    wire legal_op = legal_op_addsub || legal_op_srxl || legal_op_other;

    wire legal_w = legal_lui || legal_auipc || legal_jal || legal_jalr ||
                   legal_branch || legal_load || legal_store ||
                   legal_opimm || legal_op || is_ebreak;

    assign o_legal = legal_w;
    assign o_halt  = is_ebreak;

    // Immediate format select and immediate generator instance.
    wire [5:0] imm_format =
        (opcode == OPC_OPIMM || opcode == OPC_LOAD || opcode == OPC_JALR) ? FMT_I :
        (opcode == OPC_STORE)                                             ? FMT_S :
        (opcode == OPC_BRANCH)                                            ? FMT_B :
        (opcode == OPC_LUI || opcode == OPC_AUIPC)                        ? FMT_U :
        (opcode == OPC_JAL)                                               ? FMT_J :
                                                                             FMT_R;

    imm imm_inst (
        .i_inst      (i_inst),
        .i_format    (imm_format),
        .o_immediate (o_immediate)
    );

    // Register specifiers.
    assign o_rs1 = rs1_f;
    assign o_rs2 = rs2_f;

    // Writeback source selection.
    wire wr_alu = legal_w && (opcode == OPC_OP || opcode == OPC_OPIMM || opcode == OPC_AUIPC);
    wire wr_imm = legal_w && (opcode == OPC_LUI);
    wire wr_pc4 = legal_w && (opcode == OPC_JAL || opcode == OPC_JALR);
    wire wr_mem = legal_w && (opcode == OPC_LOAD);
    wire writes_rd = wr_alu || wr_imm || wr_pc4 || wr_mem;

    assign o_rd     = writes_rd ? rd_f : 5'd0;
    assign o_rd_sel = {wr_mem, wr_pc4, wr_imm, wr_alu};

    // ALU control.
    assign o_op1_sel = (opcode == OPC_AUIPC);
    assign o_op2_sel = (opcode == OPC_OPIMM) || (opcode == OPC_LOAD) ||
                        (opcode == OPC_STORE) || (opcode == OPC_AUIPC) ||
                        (opcode == OPC_JALR);

    assign o_alu_opsel    = (opcode == OPC_OP || opcode == OPC_OPIMM) ? funct3 : 3'b000;
    assign o_alu_sub      = (opcode == OPC_OP) && (funct3 == 3'b000) && (funct7 == 7'b0100000);
    assign o_alu_unsigned = ((opcode == OPC_OP || opcode == OPC_OPIMM) && (funct3 == 3'b011)) ||
                             ((opcode == OPC_BRANCH) && funct3[1]);
    assign o_alu_arith    = (funct7 == 7'b0100000);

    // Branch / jump control.
    assign o_branch          = legal_w && (opcode == OPC_BRANCH);
    assign o_jump            = legal_w && (opcode == OPC_JAL || opcode == OPC_JALR);
    assign o_branch_equal    = ~funct3[2];
    assign o_branch_unsigned = funct3[1];
    assign o_branch_invert   = funct3[0];
    assign o_pc_sel          = (opcode == OPC_JALR);

    // Data-memory control.
    wire is_mem = legal_w && (opcode == OPC_LOAD || opcode == OPC_STORE);

    assign o_dmem_ren  = legal_w && (opcode == OPC_LOAD);
    assign o_dmem_wen  = legal_w && (opcode == OPC_STORE);
    assign o_dmem_memb = is_mem && (funct3[1:0] == 2'b00);
    assign o_dmem_memh = is_mem && (funct3[1:0] == 2'b01);
    assign o_dmem_memw = is_mem && (funct3[1:0] == 2'b10);
    assign o_dmem_memu = is_mem && funct3[2];
    assign o_dmem_align = o_dmem_memw ? 2'b11 :
                           o_dmem_memh ? 2'b01 :
                                         2'b00;

endmodule

`default_nettype wire
