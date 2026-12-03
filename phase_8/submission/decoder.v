`default_nettype none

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
    // [0] = ALU result (including the RV32M multiply/divide result)
    // [1] = immediate
    // [2] = PC + 4
    // [3] = memory
    // [4] = floating-point unit integer result (F extension): fmv.x.w,
    //       fclass.s, feq/flt/fle.s, fcvt.w[u].s, and the old CSR value
    //       for the CSR instructions.
    output wire [ 4:0] o_rd_sel,
    // Asserted for the RV32M instructions (OP opcode, funct7 = 0000001).
    // The ALU then performs the multiply/divide operation selected by
    // `o_alu_opsel` (the instruction's funct3).
    output wire        o_mext,
    // F extension. The floating-point unit decodes the details of its own
    // instructions (funct7, rs2, rm) from the instruction word; the decoder
    // only reports legality and which register file each operand uses.
    //
    // Asserted for instructions executed by the floating-point unit: every
    // OP-FP and fused multiply-add instruction, and the CSR instructions on
    // fflags/frm/fcsr. flw/fsw are ordinary memory accesses and are not
    // included.
    output wire        o_fpu,
    // Asserted when the instruction reads floating-point rs1/rs2/rs3. The
    // register addresses are the usual `o_rs1`/`o_rs2` fields, plus `o_rs3`
    // (bits [31:27]) for the fused multiply-add instructions.
    output wire        o_frs1_en,
    output wire        o_frs2_en,
    output wire        o_frs3_en,
    output wire [ 4:0] o_rs3,
    // Asserted when the instruction writes floating-point register rd
    // (bits [11:7]). For these instructions `o_rd` is 5'd0, since they do
    // not write the integer register file.
    output wire        o_frd_en,
    // If asserted, the PC jumps to the target address calculated by the ALU
    // rather than directly to the PC + immediate. This is used for JALR.
    output wire        o_pc_sel
);

    // Instruction field extraction.
    wire [6:0] opcode = i_inst[6:0];
    wire [4:0] rd_f   = i_inst[11:7];
    wire [2:0] funct3 = i_inst[14:12];
    wire [4:0] rs1_f  = i_inst[19:15];
    wire [4:0] rs2_f  = i_inst[24:20];
    wire [6:0] funct7 = i_inst[31:25];
    wire [4:0] rs3_f  = i_inst[31:27];
    wire [1:0] fmt    = i_inst[26:25];
    wire [11:0] csr   = i_inst[31:20];

    // Opcode encodings.
    localparam [6:0] OPC_LUI      = 7'b0110111;
    localparam [6:0] OPC_AUIPC    = 7'b0010111;
    localparam [6:0] OPC_JAL      = 7'b1101111;
    localparam [6:0] OPC_JALR     = 7'b1100111;
    localparam [6:0] OPC_BRANCH   = 7'b1100011;
    localparam [6:0] OPC_LOAD     = 7'b0000011;
    localparam [6:0] OPC_STORE    = 7'b0100011;
    localparam [6:0] OPC_OPIMM    = 7'b0010011;
    localparam [6:0] OPC_OP       = 7'b0110011;
    localparam [6:0] OPC_LOAD_FP  = 7'b0000111;
    localparam [6:0] OPC_STORE_FP = 7'b0100111;
    localparam [6:0] OPC_OP_FP    = 7'b1010011;
    localparam [6:0] OPC_MADD     = 7'b1000011;
    localparam [6:0] OPC_MSUB     = 7'b1000111;
    localparam [6:0] OPC_NMSUB    = 7'b1001011;
    localparam [6:0] OPC_NMADD    = 7'b1001111;
    localparam [6:0] OPC_SYSTEM   = 7'b1110011;

    // One-hot instruction formats fed to the immediate generator.
    localparam [5:0] FMT_R = 6'b000001;
    localparam [5:0] FMT_I = 6'b000010;
    localparam [5:0] FMT_S = 6'b000100;
    localparam [5:0] FMT_B = 6'b001000;
    localparam [5:0] FMT_U = 6'b010000;
    localparam [5:0] FMT_J = 6'b100000;

    // Check rounding-mode legality and detect the ebreak instruction.
    wire rm_legal = (funct3 != 3'b101) && (funct3 != 3'b110);
    wire is_ebreak = (i_inst == 32'h00100073);

    // Decode the basic RV32I instruction classes.
    wire legal_lui    = (opcode == OPC_LUI);
    wire legal_auipc  = (opcode == OPC_AUIPC);
    wire legal_jal    = (opcode == OPC_JAL);
    wire legal_jalr   = (opcode == OPC_JALR) && (funct3 == 3'b000);
    wire legal_branch = (opcode == OPC_BRANCH) &&
                        ((funct3 == 3'b000) || (funct3 == 3'b001) ||
                         (funct3 == 3'b100) || (funct3 == 3'b101) ||
                         (funct3 == 3'b110) || (funct3 == 3'b111));
    wire legal_load   = (opcode == OPC_LOAD) &&
                        ((funct3 == 3'b000) || (funct3 == 3'b001) ||
                         (funct3 == 3'b010) || (funct3 == 3'b100) ||
                         (funct3 == 3'b101));
    wire legal_store  = (opcode == OPC_STORE) &&
                        ((funct3 == 3'b000) || (funct3 == 3'b001) ||
                         (funct3 == 3'b010));

    // Validate RV32I immediate arithmetic and shift encodings.
    wire legal_opimm_basic = (opcode == OPC_OPIMM) &&
                             ((funct3 == 3'b000) || (funct3 == 3'b010) ||
                              (funct3 == 3'b011) || (funct3 == 3'b100) ||
                              (funct3 == 3'b110) || (funct3 == 3'b111));
    wire legal_opimm_slli = (opcode == OPC_OPIMM) && (funct3 == 3'b001) &&
                            (funct7 == 7'b0000000);
    wire legal_opimm_srxi = (opcode == OPC_OPIMM) && (funct3 == 3'b101) &&
                            ((funct7 == 7'b0000000) || (funct7 == 7'b0100000));
    wire legal_opimm = legal_opimm_basic || legal_opimm_slli || legal_opimm_srxi;

    // Validate RV32I register-register operations and RV32M instructions.
    wire legal_op_addsub = (opcode == OPC_OP) && (funct3 == 3'b000) &&
                           ((funct7 == 7'b0000000) || (funct7 == 7'b0100000));
    wire legal_op_srxl = (opcode == OPC_OP) && (funct3 == 3'b101) &&
                         ((funct7 == 7'b0000000) || (funct7 == 7'b0100000));
    wire legal_op_other = (opcode == OPC_OP) &&
                          ((funct3 == 3'b001) || (funct3 == 3'b010) ||
                           (funct3 == 3'b011) || (funct3 == 3'b100) ||
                           (funct3 == 3'b110) || (funct3 == 3'b111)) &&
                          (funct7 == 7'b0000000);
    wire legal_rv32i_op = legal_op_addsub || legal_op_srxl || legal_op_other;
    wire legal_mext = (opcode == OPC_OP) && (funct7 == 7'b0000001);
    wire legal_op = legal_rv32i_op || legal_mext;

    // Decode floating-point load and store instructions.
    wire legal_flw = (opcode == OPC_LOAD_FP) && (funct3 == 3'b010);
    wire legal_fsw = (opcode == OPC_STORE_FP) && (funct3 == 3'b010);

    // Decode floating-point arithmetic operations that use a rounding mode.
    wire opfp_add   = (opcode == OPC_OP_FP) && (funct7 == 7'b0000000) && rm_legal;
    wire opfp_sub   = (opcode == OPC_OP_FP) && (funct7 == 7'b0000100) && rm_legal;
    wire opfp_mul   = (opcode == OPC_OP_FP) && (funct7 == 7'b0001000) && rm_legal;
    wire opfp_div   = (opcode == OPC_OP_FP) && (funct7 == 7'b0001100) && rm_legal;
    wire opfp_sqrt  = (opcode == OPC_OP_FP) && (funct7 == 7'b0101100) &&
                      (rs2_f == 5'b00000) && rm_legal;
    
    // Decode floating-point sign injection, min/max, and comparison operations.
    wire opfp_sign  = (opcode == OPC_OP_FP) && (funct7 == 7'b0010000) &&
                      ((funct3 == 3'b000) || (funct3 == 3'b001) || (funct3 == 3'b010));
    wire opfp_minmax = (opcode == OPC_OP_FP) && (funct7 == 7'b0010100) &&
                       ((funct3 == 3'b000) || (funct3 == 3'b001));
    wire opfp_cmp = (opcode == OPC_OP_FP) && (funct7 == 7'b1010000) &&
                    ((funct3 == 3'b000) || (funct3 == 3'b001) || (funct3 == 3'b010));
    
    // Decode floating-point conversion operations.
    wire opfp_cvt_to_int = (opcode == OPC_OP_FP) && (funct7 == 7'b1100000) &&
                           ((rs2_f == 5'b00000) || (rs2_f == 5'b00001)) && rm_legal;
    wire opfp_cvt_to_fp = (opcode == OPC_OP_FP) && (funct7 == 7'b1101000) &&
                          ((rs2_f == 5'b00000) || (rs2_f == 5'b00001)) && rm_legal;
    
    // Decode floating-point moves and classification.
    wire opfp_fmv_x_w = (opcode == OPC_OP_FP) && (funct7 == 7'b1110000) &&
                        (rs2_f == 5'b00000) && (funct3 == 3'b000);
    wire opfp_fclass = (opcode == OPC_OP_FP) && (funct7 == 7'b1110000) &&
                       (rs2_f == 5'b00000) && (funct3 == 3'b001);
    wire opfp_fmv_w_x = (opcode == OPC_OP_FP) && (funct7 == 7'b1111000) &&
                        (rs2_f == 5'b00000) && (funct3 == 3'b000);

    // Combine all legal OP-FP instruction encodings.
    wire legal_opfp = opfp_add || opfp_sub || opfp_mul || opfp_div || opfp_sqrt ||
                      opfp_sign || opfp_minmax || opfp_cmp || opfp_cvt_to_int ||
                      opfp_cvt_to_fp || opfp_fmv_x_w || opfp_fclass || opfp_fmv_w_x;

    // Decode the four fused multiply-add instruction opcodes.
    wire fused_opcode = (opcode == OPC_MADD) || (opcode == OPC_MSUB) ||
                        (opcode == OPC_NMSUB) || (opcode == OPC_NMADD);
    wire legal_fused = fused_opcode && (fmt == 2'b00) && rm_legal;

    // Accept CSR operations only for fflags, frm, and fcsr.
    wire csr_addr_legal = (csr == 12'h001) || (csr == 12'h002) || (csr == 12'h003);
    wire csr_funct_legal = (funct3 == 3'b001) || (funct3 == 3'b010) ||
                           (funct3 == 3'b011) || (funct3 == 3'b101) ||
                           (funct3 == 3'b110) || (funct3 == 3'b111);
    wire legal_csr = (opcode == OPC_SYSTEM) && csr_funct_legal && csr_addr_legal;

    // Combine every legal RV32I, RV32M, RV32F, CSR, and ebreak instruction.
    wire legal_w = legal_lui || legal_auipc || legal_jal || legal_jalr ||
                   legal_branch || legal_load || legal_store || legal_opimm ||
                   legal_op || legal_flw || legal_fsw || legal_opfp ||
                   legal_fused || legal_csr || is_ebreak;

    // Drive the main legality and extension-control signals.
    assign o_legal = legal_w;
    assign o_halt  = is_ebreak;
    assign o_mext  = legal_mext;
    assign o_fpu   = legal_opfp || legal_fused || legal_csr;

    // Select the immediate format required by each instruction class.
    wire [5:0] imm_format =
        ((opcode == OPC_OPIMM) || (opcode == OPC_LOAD) || (opcode == OPC_JALR) ||
         (opcode == OPC_LOAD_FP)) ? FMT_I :
        ((opcode == OPC_STORE) || (opcode == OPC_STORE_FP)) ? FMT_S :
        (opcode == OPC_BRANCH) ? FMT_B :
        ((opcode == OPC_LUI) || (opcode == OPC_AUIPC)) ? FMT_U :
        (opcode == OPC_JAL) ? FMT_J : FMT_R;

    // Generate the immediate value from the selected instruction format.
    imm imm_inst (
        .i_inst(i_inst),
        .i_format(imm_format),
        .o_immediate(o_immediate)
    );

    // Forward the three register-address fields from the instruction.
    assign o_rs1 = rs1_f;
    assign o_rs2 = rs2_f;
    assign o_rs3 = rs3_f;

    // Identify which floating-point source registers are read by the instruction.
    assign o_frs1_en = legal_fused || opfp_add || opfp_sub || opfp_mul || opfp_div ||
                       opfp_sqrt || opfp_sign || opfp_minmax || opfp_cmp ||
                       opfp_cvt_to_int || opfp_fmv_x_w || opfp_fclass;
    assign o_frs2_en = legal_fused || opfp_add || opfp_sub || opfp_mul || opfp_div ||
                       opfp_sign || opfp_minmax || opfp_cmp || legal_fsw;
    assign o_frs3_en = legal_fused;

    // Identify instructions that write a floating-point destination register.
    wire fp_result_op = opfp_add || opfp_sub || opfp_mul || opfp_div || opfp_sqrt ||
                        opfp_sign || opfp_minmax || opfp_cvt_to_fp || opfp_fmv_w_x ||
                        legal_fused;
    assign o_frd_en = legal_flw || fp_result_op;

    // Select which datapath source writes an integer destination register.
    wire wr_alu = legal_w && ((opcode == OPC_OP) || (opcode == OPC_OPIMM) ||
                              (opcode == OPC_AUIPC));
    wire wr_imm = legal_lui;
    wire wr_pc4 = legal_jal || legal_jalr;
    wire wr_mem = legal_load;
    wire wr_fpu_int = opfp_cmp || opfp_cvt_to_int || opfp_fmv_x_w || opfp_fclass || legal_csr;
    wire writes_int_rd = wr_alu || wr_imm || wr_pc4 || wr_mem || wr_fpu_int;

    // Drive the integer destination register and one-hot writeback selector.
    assign o_rd = writes_int_rd ? rd_f : 5'd0;
    assign o_rd_sel = {wr_fpu_int, wr_mem, wr_pc4, wr_imm, wr_alu};

    // Select the ALU operand sources and operation controls.
    wire addr_mem = legal_load || legal_store || legal_flw || legal_fsw;
    assign o_op1_sel = legal_auipc;
    assign o_op2_sel = legal_opimm || addr_mem || legal_auipc || legal_jalr;
    assign o_alu_opsel = (legal_op || legal_opimm) ? funct3 : 3'b000;
    assign o_alu_sub = legal_rv32i_op && (funct3 == 3'b000) && (funct7 == 7'b0100000);
    assign o_alu_unsigned = ((legal_op || legal_opimm) && (funct3 == 3'b011)) ||
                            (legal_branch && funct3[1]);
    assign o_alu_arith = (funct7 == 7'b0100000);

    // Generate branch and jump control signals.
    assign o_branch = legal_branch;
    assign o_jump = legal_jal || legal_jalr;
    assign o_branch_equal = ~funct3[2];
    assign o_branch_unsigned = funct3[1];
    assign o_branch_invert = funct3[0];
    assign o_pc_sel = legal_jalr;

    // Generate load/store size, sign, and alignment controls for integer and FP memory accesses.
    wire int_mem = legal_load || legal_store;
    assign o_dmem_ren = legal_load || legal_flw;
    assign o_dmem_wen = legal_store || legal_fsw;
    assign o_dmem_memb = int_mem && (funct3[1:0] == 2'b00);
    assign o_dmem_memh = int_mem && (funct3[1:0] == 2'b01);
    assign o_dmem_memw = (int_mem && (funct3[1:0] == 2'b10)) || legal_flw || legal_fsw;
    assign o_dmem_memu = int_mem && funct3[2];
    assign o_dmem_align = o_dmem_memb ? 2'b00 :
                          o_dmem_memh ? 2'b01 :
                          o_dmem_memw ? 2'b11 : 2'b00;

endmodule

`default_nettype wire
