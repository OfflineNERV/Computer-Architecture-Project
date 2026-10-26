`default_nettype none

// A hart ("hardware thread") is one complete RISC-V CPU: it fetches an
// instruction, decodes it, executes it, and writes the result back. This one
// is single-cycle, so all four of those happen in the same clock cycle and
// exactly one instruction retires every cycle -- there are no bubbles and no
// pipeline stages.
//
// You do not write the datapath blocks again here. Instantiate the four
// modules from phase 2 (`alu`, `rf`, `decoder`, which itself contains `imm`)
// and wire them together, then add the parts phase 2 did not have: the
// program counter, the branch/jump target logic, and the memory interfaces.
//
// Remember the two small changes phase 3 needs from your phase 2 modules:
// `rf` is instantiated with BYPASS_EN = 0 (a single-cycle design writes back
// on the same edge the next read samples, so there is nothing to bypass),
// and `rf` no longer has a write enable -- gate a write by driving its write
// address to 5'd0 instead. Do not instantiate a second copy of `imm`; your
// `decoder` already contains one.
module hart #(
    // The address the program counter is initialized to on reset. The first
    // instruction to retire after `i_rst` deasserts must be the one fetched
    // from this address.
    parameter RESET_ADDR = 32'h00000000
) (
    // Global clock.
    input  wire        i_clk,
    // Synchronous active-high reset.
    input  wire        i_rst,

    // ---- Instruction memory ------------------------------------------
    // The instruction memory is external to your design, read-only, and
    // combinational: the word at `o_imem_raddr` appears on `i_imem_rdata`
    // in the same cycle, with no clock edge and no latency.
    //
    // Address of the instruction to fetch. One instruction per cycle,
    // always 4-byte aligned.
    output wire [31:0] o_imem_raddr,
    // The instruction word stored at `o_imem_raddr`.
    input  wire [31:0] i_imem_rdata,

    // ---- Data memory -------------------------------------------------
    // The data memory is also external and combinational: reads need no
    // clock edge, and writes commit on the next clock edge.
    //
    // Data address. This is **always word-aligned** -- the low two bits of
    // the computed byte address never reach memory. Which bytes inside that
    // word are touched is `o_dmem_mask`'s job, not the address's.
    output wire [31:0] o_dmem_addr,
    // Read enable. Must never be high in the same cycle as `o_dmem_wen`.
    output wire        o_dmem_ren,
    // Write enable.
    output wire        o_dmem_wen,
    // Store data. Only the byte lanes selected by `o_dmem_mask` are used;
    // the rest are ignored, so they may hold anything. For a sub-word store
    // (`sb`, `sh`), the byte(s) must be positioned in the lane(s) they are
    // being written to, not left at the bottom of the word.
    output wire [31:0] o_dmem_wdata,
    // Which of the four byte lanes of the word at `o_dmem_addr` are read or
    // written. A byte access asserts one lane, a half-word two adjacent
    // lanes, and a word all four.
    output wire [ 3:0] o_dmem_mask,
    // The full 32-bit word at `o_dmem_addr`, regardless of the mask.
    // Extracting the requested bytes and sign- or zero-extending them
    // (`lb`/`lh` vs `lbu`/`lhu`) is this module's job.
    input  wire [31:0] i_dmem_rdata,

    // ---- Retire interface --------------------------------------------
    // These outputs are not part of RV32I. They exist so a testbench can see
    // what your design actually did each cycle. Drive every one of them
    // appropriately on every cycle; all of them are checked on every
    // retiring instruction.
    //
    // An instruction retired this cycle. Because the design is
    // single-cycle, this is high every cycle after `i_rst` deasserts,
    // through the cycle `o_retire_halt` fires.
    output wire        o_retire_valid,
    // The raw instruction word that was fetched and retired this cycle.
    output wire [31:0] o_retire_inst,
    // The instruction was an illegal encoding, or a misaligned data access
    // (a half-word access at an odd address, or a word access at an address
    // that is not a multiple of four -- a byte access is never misaligned).
    // A trapping instruction has no side effects: no memory access happens,
    // `o_retire_rd_waddr` is 5'd0, and control flow is not redirected
    // (there is no trap vector in this interface, so `o_retire_next_pc` is
    // still the pc plus four).
    output wire        o_retire_trap,
    // The instruction is `ebreak`, and execution should halt. Like a trap,
    // it reads nothing, writes nothing, and touches no memory.
    output wire        o_retire_halt,
    // First source register address, and the value read from it.
    // Instructions that do not read a first source register (`lui`,
    // `auipc`, `jal`, and illegal encodings) must report 5'd0 here.
    output wire [ 4:0] o_retire_rs1_raddr,
    output wire [31:0] o_retire_rs1_rdata,
    // Second source register address, and the value read from it. Only
    // R-type, store and branch instructions read a second source register;
    // everything else must report 5'd0 here.
    output wire [ 4:0] o_retire_rs2_raddr,
    output wire [31:0] o_retire_rs2_rdata,
    // Destination register address, and the value written to it. When the
    // instruction writes no register, this address must be 5'd0 -- the same
    // convention the decoder used in phase 2, and what discards the write
    // in the register file. The address is checked on every instruction,
    // including trapping ones; the data only matters when the address is
    // nonzero.
    output wire [ 4:0] o_retire_rd_waddr,
    output wire [31:0] o_retire_rd_wdata,
    // The address this instruction was fetched from.
    output wire [31:0] o_retire_pc,
    // The address the next instruction will be fetched from: the pc plus
    // four, or the branch or jump target when a branch is taken or a jump
    // is executed. This is what proves your branch targets, `jal`/`jalr`
    // targets, and `jalr`'s cleared low bit are right.
    output wire [31:0] o_retire_next_pc
);
    // Your implementation goes under here
    // ------------------------------------

    // ---- Program counter ----------------------------------------------
    // Only the register itself is declared here; the always block that
    // drives it is placed later, after `next_pc` has been declared, for
    // compatibility with tools/versions that are strict about forward
    // references to a wire from inside a procedural block.
    reg [31:0] pc;

    assign o_imem_raddr = pc;
    wire [31:0] inst = i_imem_rdata;

    // ---- Decoder (contains imm) ----------------------------------------
    wire        d_legal;
    wire        d_halt;
    wire [ 4:0] d_rs1;
    wire [ 4:0] d_rs2;
    wire [ 4:0] d_rd;
    wire [31:0] d_imm;
    wire        d_op1_sel;
    wire        d_op2_sel;
    wire [ 2:0] d_alu_opsel;
    wire        d_alu_sub;
    wire        d_alu_unsigned;
    wire        d_alu_arith;
    wire        d_branch;
    wire        d_jump;
    wire        d_branch_equal;
    wire        d_branch_unsigned;
    wire        d_branch_invert;
    wire        d_dmem_ren;
    wire        d_dmem_wen;
    wire [ 1:0] d_dmem_align;
    wire        d_dmem_memb;
    wire        d_dmem_memh;
    wire        d_dmem_memw;
    wire        d_dmem_memu;
    wire [ 3:0] d_rd_sel;
    wire        d_pc_sel;

    decoder dec (
        .i_inst            (inst),
        .o_legal           (d_legal),
        .o_halt            (d_halt),
        .o_rs1             (d_rs1),
        .o_rs2             (d_rs2),
        .o_rd              (d_rd),
        .o_immediate       (d_imm),
        .o_op1_sel         (d_op1_sel),
        .o_op2_sel         (d_op2_sel),
        .o_alu_opsel       (d_alu_opsel),
        .o_alu_sub         (d_alu_sub),
        .o_alu_unsigned    (d_alu_unsigned),
        .o_alu_arith       (d_alu_arith),
        .o_branch          (d_branch),
        .o_jump            (d_jump),
        .o_branch_equal    (d_branch_equal),
        .o_branch_unsigned (d_branch_unsigned),
        .o_branch_invert   (d_branch_invert),
        .o_dmem_ren        (d_dmem_ren),
        .o_dmem_wen        (d_dmem_wen),
        .o_dmem_align      (d_dmem_align),
        .o_dmem_memb       (d_dmem_memb),
        .o_dmem_memh       (d_dmem_memh),
        .o_dmem_memw       (d_dmem_memw),
        .o_dmem_memu       (d_dmem_memu),
        .o_rd_sel          (d_rd_sel),
        .o_pc_sel          (d_pc_sel)
    );

    // ---- Register file ---------------------------------------------------
    wire [31:0] rs1_data;
    wire [31:0] rs2_data;
    wire [ 4:0] rd_waddr_final;
    wire [31:0] rd_wdata;

    rf #(.BYPASS_EN(0)) rf_inst (
        .i_clk      (i_clk),
        .i_rst      (i_rst),
        .i_rs1_raddr(d_rs1),
        .o_rs1_rdata(rs1_data),
        .i_rs2_raddr(d_rs2),
        .o_rs2_rdata(rs2_data),
        .i_rd_waddr (rd_waddr_final),
        .i_rd_wdata (rd_wdata)
    );

    // ---- ALU operand muxes and instance ------------------------------
    wire [31:0] alu_op1 = d_op1_sel ? pc       : rs1_data;
    wire [31:0] alu_op2 = d_op2_sel ? d_imm    : rs2_data;

    wire [31:0] alu_result;
    wire        alu_eq;
    wire        alu_slt;

    alu alu_inst (
        .i_opsel   (d_alu_opsel),
        .i_sub     (d_alu_sub),
        .i_unsigned(d_alu_unsigned),
        .i_arith   (d_alu_arith),
        .i_op1     (alu_op1),
        .i_op2     (alu_op2),
        .o_result  (alu_result),
        .o_eq      (alu_eq),
        .o_slt     (alu_slt)
    );

    // ---- Branch / jump target and next-pc selection --------------------
    wire branch_cond_raw   = d_branch_equal ? alu_eq : alu_slt;
    wire branch_cond       = d_branch_invert ? ~branch_cond_raw : branch_cond_raw;
    wire branch_taken      = d_branch && branch_cond;

    wire [31:0] pc_plus4        = pc + 32'd4;
    wire [31:0] branch_jal_addr = pc + d_imm;
    wire [31:0] jalr_addr       = {alu_result[31:1], 1'b0};
    wire [31:0] target_addr     = d_pc_sel ? jalr_addr : branch_jal_addr;

    wire redirect = branch_taken || d_jump;
    wire [31:0] next_pc = redirect ? target_addr : pc_plus4;

    always @(posedge i_clk) begin
        if (i_rst)
            pc <= RESET_ADDR;
        else
            pc <= next_pc;
    end

    // ---- Data memory address / alignment / mask -------------------------
    wire [ 1:0] mem_off  = alu_result[1:0];
    wire        mem_active = d_dmem_ren || d_dmem_wen;
    wire        misaligned = mem_active && ((mem_off & d_dmem_align) != 2'b00);
    wire        trap       = (~d_legal) || misaligned;

    wire [3:0] mask_byte = (mem_off == 2'b00) ? 4'b0001 :
                            (mem_off == 2'b01) ? 4'b0010 :
                            (mem_off == 2'b10) ? 4'b0100 :
                                                  4'b1000;
    wire [3:0] mask_half = (mem_off == 2'b10) ? 4'b1100 : 4'b0011;
    wire [3:0] mask_word = 4'b1111;

    wire [3:0] dmem_mask = d_dmem_memb ? mask_byte :
                            d_dmem_memh ? mask_half :
                            d_dmem_memw ? mask_word :
                                          4'b0000;

    // Store data, positioned in the byte lane(s) it is being written to.
    wire [31:0] store_shift0 = rs2_data;
    wire [31:0] store_shift1 = {rs2_data[23:0], 8'b0};
    wire [31:0] store_shift2 = {rs2_data[15:0], 16'b0};
    wire [31:0] store_shift3 = {rs2_data[7:0], 24'b0};

    wire [31:0] store_data = (mem_off == 2'b00) ? store_shift0 :
                              (mem_off == 2'b01) ? store_shift1 :
                              (mem_off == 2'b10) ? store_shift2 :
                                                    store_shift3;

    wire mem_ren_final = d_dmem_ren && !trap;
    wire mem_wen_final = d_dmem_wen && !trap;

    assign o_dmem_addr  = {alu_result[31:2], 2'b00};
    assign o_dmem_ren   = mem_ren_final;
    assign o_dmem_wen   = mem_wen_final;
    assign o_dmem_wdata = store_data;
    assign o_dmem_mask  = dmem_mask;

    // ---- Load data extraction / extension -------------------------------
    wire [7:0] load_byte = (mem_off == 2'b00) ? i_dmem_rdata[ 7: 0] :
                            (mem_off == 2'b01) ? i_dmem_rdata[15: 8] :
                            (mem_off == 2'b10) ? i_dmem_rdata[23:16] :
                                                  i_dmem_rdata[31:24];

    wire [15:0] load_half = mem_off[1] ? i_dmem_rdata[31:16] : i_dmem_rdata[15:0];

    wire [31:0] load_byte_ext = d_dmem_memu ? {24'b0, load_byte}
                                             : {{24{load_byte[7]}}, load_byte};
    wire [31:0] load_half_ext = d_dmem_memu ? {16'b0, load_half}
                                             : {{16{load_half[15]}}, load_half};

    wire [31:0] load_data = d_dmem_memb ? load_byte_ext :
                             d_dmem_memh ? load_half_ext :
                                           i_dmem_rdata;

    // ---- Writeback data mux ---------------------------------------------
    assign rd_wdata = d_rd_sel[3] ? load_data  :
                       d_rd_sel[2] ? pc_plus4   :
                       d_rd_sel[1] ? d_imm      :
                                     alu_result;

    assign rd_waddr_final = trap ? 5'd0 : d_rd;

    // ---- Retire-signal rs1/rs2 "reads this operand" classification ------
    // This mirrors the opcode classes in decoder.v; only an instruction
    // that legally falls in the right class is reported as reading a
    // source register (an illegal encoding, or one of lui/auipc/jal, is
    // reported as reading x0 instead, regardless of what garbage sits in
    // its rs1/rs2 fields).
    localparam [6:0] OPC_JALR   = 7'b1100111;
    localparam [6:0] OPC_BRANCH = 7'b1100011;
    localparam [6:0] OPC_LOAD   = 7'b0000011;
    localparam [6:0] OPC_STORE  = 7'b0100011;
    localparam [6:0] OPC_OPIMM  = 7'b0010011;
    localparam [6:0] OPC_OP     = 7'b0110011;

    wire [6:0] opcode = inst[6:0];

    wire reads_rs1 = d_legal && (opcode == OPC_OP    || opcode == OPC_OPIMM ||
                                  opcode == OPC_LOAD  || opcode == OPC_STORE ||
                                  opcode == OPC_BRANCH || opcode == OPC_JALR);
    wire reads_rs2 = d_legal && (opcode == OPC_OP || opcode == OPC_STORE ||
                                  opcode == OPC_BRANCH);

    // ---- Output assignments ----------------------------------------------
    assign o_retire_valid     = ~i_rst;
    assign o_retire_inst      = inst;
    assign o_retire_trap      = trap;
    assign o_retire_halt      = d_halt;
    assign o_retire_rs1_raddr = reads_rs1 ? d_rs1 : 5'd0;
    assign o_retire_rs1_rdata = rs1_data;
    assign o_retire_rs2_raddr = reads_rs2 ? d_rs2 : 5'd0;
    assign o_retire_rs2_rdata = rs2_data;
    assign o_retire_rd_waddr  = rd_waddr_final;
    assign o_retire_rd_wdata  = rd_wdata;
    assign o_retire_pc        = pc;
    assign o_retire_next_pc   = next_pc;

endmodule

`default_nettype wire
