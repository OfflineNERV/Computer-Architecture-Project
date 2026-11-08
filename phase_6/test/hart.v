`default_nettype none

module hart #(
    // After reset, the program counter (PC) should be initialized to this
    // address and start executing instructions from there.
    parameter RESET_ADDR = 32'h00000000,
    // When set, pipeline forwarding optimizations are enabled.
    parameter FWD_EN = 1,
    // When set, register file bypassing is enabled.
    parameter BYPASS_EN = 1,
    // Cache configuration. Pass these down unchanged to the instruction
    // cache and the data cache (see cache.v). The testbench sets all five,
    // so these defaults are never used for grading.
    parameter EVICT_POLICY = 0,
    parameter NUM_WAYS     = 1,
    parameter CACHE_SIZE   = 16,
    parameter BLOCK_SIZE   = 128,
    parameter PREFETCH_EN  = 0
) (
    // Global clock.
    input  wire        i_clk,
    // Synchronous active-high reset.
    input  wire        i_rst,
    // Phase 4's combinational instruction and data memory ports are now
    // internal: they connect the pipeline to two `cache` instances inside
    // the hart, one for instructions and one for data. What leaves the hart
    // is the caches' memory side, one block (BLOCK_SIZE bytes) per transfer,
    // against a main memory with a fixed delay:
    //  * o_*mem_rd is a one-cycle request for the line at o_*mem_rd_addr
    //    (line aligned); i_*mem_valid is high for one cycle when that line
    //    is on i_*mem_rd_data. Requests are answered in order.
    //  * o_dmem_wr is a one-cycle line write; o_dmem_wr_be has one bit per
    //    byte (all ones for a dirty write-back, only the stored bytes for a
    //    write-through). Instructions are read only, so there is no
    //    instruction-side write port.
    output wire                    o_imem_rd,
    output wire [31:0]             o_imem_rd_addr,
    input  wire                    i_imem_valid,
    input  wire [BLOCK_SIZE*8-1:0] i_imem_rd_data,
    output wire                    o_dmem_rd,
    output wire [31:0]             o_dmem_rd_addr,
    input  wire                    i_dmem_valid,
    input  wire [BLOCK_SIZE*8-1:0] i_dmem_rd_data,
    output wire                    o_dmem_wr,
    output wire [31:0]             o_dmem_wr_addr,
    output wire [BLOCK_SIZE*8-1:0] o_dmem_wr_data,
    output wire [BLOCK_SIZE-1:0]   o_dmem_wr_be,
    // The output `retire` interface is used to signal to the testbench that
    // the CPU has completed and retired an instruction. A single cycle
    // implementation will assert this every cycle; however, a pipelined
    // implementation that needs to stall (due to internal hazards or waiting
    // on memory accesses) will not assert the signal on cycles where the
    // instruction in the writeback stage is not retiring.
    //
    // Asserted when an instruction is being retired this cycle. If this is
    // not asserted, the other retire signals are ignored and may be left invalid.
    output wire        o_retire_valid,
    // The 32 bit instruction word of the instrution being retired. This
    // should be the unmodified instruction word fetched from instruction
    // memory.
    output wire [31:0] o_retire_inst,
    // Asserted if the instruction produced a trap, due to an illegal
    // instruction, unaligned data memory access, or unaligned instruction
    // address on a taken branch or jump.
    output wire        o_retire_trap,
    // Asserted if the instruction is an `ebreak` instruction used to halt the
    // processor. This is used for debugging and testing purposes to end
    // a program.
    output wire        o_retire_halt,
    // The first register address read by the instruction being retired. If
    // the instruction does not read from a register (like `lui`), this
    // should be 5'd0.
    output wire [ 4:0] o_retire_rs1_raddr,
    // The second register address read by the instruction being retired. If
    // the instruction does not read from a second register (like `addi`), this
    // should be 5'd0.
    output wire [ 4:0] o_retire_rs2_raddr,
    // The first source register data read from the register file (in the
    // decode stage) for the instruction being retired. If rs1 is 5'd0, this
    // should also be 32'd0.
    output wire [31:0] o_retire_rs1_rdata,
    // The second source register data read from the register file (in the
    // decode stage) for the instruction being retired. If rs2 is 5'd0, this
    // should also be 32'd0.
    output wire [31:0] o_retire_rs2_rdata,
    // The destination register address written by the instruction being
    // retired. If the instruction does not write to a register (like `sw`),
    // this should be 5'd0.
    output wire [ 4:0] o_retire_rd_waddr,
    // The destination register data written to the register file in the
    // writeback stage by this instruction. If rd is 5'd0, this field is
    // ignored and can be treated as a don't care.
    output wire [31:0] o_retire_rd_wdata,
    output wire [31:0] o_retire_dmem_addr,
    output wire [ 3:0] o_retire_dmem_mask,
    output wire        o_retire_dmem_ren,
    output wire        o_retire_dmem_wen,
    output wire [31:0] o_retire_dmem_rdata,
    output wire [31:0] o_retire_dmem_wdata,
    // The current program counter of the instruction being retired - i.e.
    // the instruction memory address that the instruction was fetched from.
    output wire [31:0] o_retire_pc,
    // the next program counter after the instruction is retired. For most
    // instructions, this is `o_retire_pc + 4`, but must be the branch or jump
    // target for *taken* branches and jumps.
    output wire [31:0] o_retire_next_pc,
    // F extension retire fields. The floating-point source registers read
    // by the instruction being retired (addresses are the instruction's rs1,
    // rs2 and rs3 fields) and their values as read in the decode stage; they
    // are only meaningful for instructions that read them.
    output wire [ 4:0] o_retire_frs1_raddr,
    output wire [31:0] o_retire_frs1_rdata,
    output wire [ 4:0] o_retire_frs2_raddr,
    output wire [31:0] o_retire_frs2_rdata,
    output wire [ 4:0] o_retire_frs3_raddr,
    output wire [31:0] o_retire_frs3_rdata,
    // Asserted when the instruction being retired writes floating-point
    // register `o_retire_frd_waddr` with `o_retire_frd_wdata`. (f0 is an
    // ordinary register, so an enable is needed.)
    output wire        o_retire_frd_wen,
    output wire [ 4:0] o_retire_frd_waddr,
    output wire [31:0] o_retire_frd_wdata,
    // The accrued floating-point exception flags (fflags) after the
    // instruction being retired.
    output wire [ 4:0] o_retire_fflags

`ifdef RISCV_FORMAL
    ,`RVFI_OUTPUTS,
`endif
);

    // ==================================================================
    // 5-stage pipeline (IF, ID, EX, MEM, WB) with an instruction cache
    // in IF and a data cache in MEM.
    //
    // Stalls:
    //  * D-cache not ready  -> `freeze`: every pipeline register holds,
    //    no flush or redirect happens until the cache is ready again.
    //  * Data hazard        -> `dep_stall`: PC and IF/ID hold, a bubble
    //    goes into ID/EX (load-use with forwarding, every RAW hazard
    //    without forwarding).
    //  * I-cache not ready  -> PC holds, a bubble goes into IF/ID.
    // ==================================================================
    localparam [31:0] NOP = 32'h00000013;

    // Define the opcodes used for pipeline control and Phase 6 instructions.
    localparam [6:0] OPC_JALR   = 7'b1100111;
    localparam [6:0] OPC_BRANCH = 7'b1100011;
    localparam [6:0] OPC_LOAD   = 7'b0000011;
    localparam [6:0] OPC_STORE  = 7'b0100011;
    localparam [6:0] OPC_OPIMM  = 7'b0010011;
    localparam [6:0] OPC_OP     = 7'b0110011;
    localparam [6:0] OPC_LOAD_FP  = 7'b0000111;
    localparam [6:0] OPC_STORE_FP = 7'b0100111;
    localparam [6:0] OPC_OP_FP    = 7'b1010011;
    localparam [6:0] OPC_SYSTEM   = 7'b1110011;

    wire        freeze;
    wire        ex_stall;
    wire        pipe_stall;
    wire        dep_stall;
    wire        redirect;
    wire [31:0] redirect_target;
    wire        ex_halt;
    wire [31:0] wb_data;
    wire        ic_ready;
    wire [31:0] ic_rdata;
    wire        dc_ready;
    wire [31:0] dc_rdata;
    reg         halt_lock;

    // Freeze the whole pipeline on a data-cache miss or multi-cycle EX operation.
    assign freeze = ~dc_ready;
    assign pipe_stall = freeze | ex_stall;

    // ------------------------------------------------------------------
    // IF
    // ------------------------------------------------------------------
    reg  [31:0] pc;
    wire        stop_fetch = ex_halt | halt_lock;

    // Update the PC for redirects, stalls, or normal sequential execution.
    always @(posedge i_clk) begin
        if (i_rst)
            pc <= RESET_ADDR;
        else if (pipe_stall)
            pc <= pc;
        else if (redirect)
            pc <= redirect_target;
        else if (dep_stall | stop_fetch | ~ic_ready)
            pc <= pc;
        else
            pc <= pc + 32'd4;
    end

    // Stop fetching new instructions after an ebreak reaches execute.
    always @(posedge i_clk) begin
        if (i_rst)
            halt_lock <= 1'b0;
        else if (ex_halt & ~pipe_stall)
            halt_lock <= 1'b1;
    end

    // Instruction cache supplies fetched instructions to the IF stage.
    cache #(
        .EVICT_POLICY(EVICT_POLICY),
        .NUM_WAYS    (NUM_WAYS),
        .CACHE_SIZE  (CACHE_SIZE),
        .BLOCK_SIZE  (BLOCK_SIZE),
        .PREFETCH_EN (PREFETCH_EN)
    ) icache (
        .i_clk        (i_clk),
        .i_rst        (i_rst),
        .i_ren        (~stop_fetch),
        .i_wen        (1'b0),
        .i_addr       (pc),
        .i_mask       (4'b1111),
        .i_wdata      (32'b0),
        .i_flush      (1'b0),
        .o_ready      (ic_ready),
        .o_rdata      (ic_rdata),
        .o_mem_rd     (o_imem_rd),
        .o_mem_rd_addr(o_imem_rd_addr),
        .i_mem_valid  (i_imem_valid),
        .i_mem_rd_data(i_imem_rd_data),
        .o_mem_wr     (),
        .o_mem_wr_addr(),
        .o_mem_wr_data(),
        .o_mem_wr_be  ()
    );

    reg         ifid_valid;
    reg  [31:0] ifid_pc;
    reg  [31:0] ifid_inst;

    // IF/ID pipeline register stores the fetched instruction and program counter.
    always @(posedge i_clk) begin
        if (i_rst) begin
            ifid_valid <= 1'b0;
            ifid_pc    <= 32'b0;
            ifid_inst  <= NOP;
        end else if (pipe_stall) begin
            ifid_valid <= ifid_valid;
        end else if (redirect | stop_fetch) begin
            ifid_valid <= 1'b0;
            ifid_pc    <= 32'b0;
            ifid_inst  <= NOP;
        end else if (dep_stall) begin
            ifid_valid <= ifid_valid;
        end else if (~ic_ready) begin
            ifid_valid <= 1'b0;
            ifid_pc    <= 32'b0;
            ifid_inst  <= NOP;
        end else begin
            ifid_valid <= 1'b1;
            ifid_pc    <= pc;
            ifid_inst  <= ic_rdata;
        end
    end

    // ------------------------------------------------------------------
    // ID
    // ------------------------------------------------------------------
    wire        d_legal;
    wire        d_halt;
    wire [ 4:0] d_rs1;
    wire [ 4:0] d_rs2;
    wire [ 4:0] d_rs3;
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
    wire [ 4:0] d_rd_sel;
    wire        d_pc_sel;
    wire        d_mext;
    wire        d_fpu;
    wire        d_frs1_en;
    wire        d_frs2_en;
    wire        d_frs3_en;
    wire        d_frd_en;

    // Decode RV32I, RV32M, RV32F, memory, branch, and CSR instructions.
    decoder dec (
        .i_inst            (ifid_inst),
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
        .o_pc_sel          (d_pc_sel),
        .o_mext            (d_mext),
        .o_fpu             (d_fpu),
        .o_frs1_en         (d_frs1_en),
        .o_frs2_en         (d_frs2_en),
        .o_frs3_en         (d_frs3_en),
        .o_rs3             (d_rs3),
        .o_frd_en          (d_frd_en)
    );

    // Determine which integer and floating-point source registers the instruction actually uses.
    wire [6:0] id_opc = ifid_inst[6:0];
    wire [2:0] id_funct3 = ifid_inst[14:12];
    wire id_csr_reg = (id_opc == OPC_SYSTEM) && !id_funct3[2] &&
                      (id_funct3 != 3'b000) && (id_funct3 != 3'b100);
    wire id_cvt_from_int = (id_opc == OPC_OP_FP) &&
                           ((ifid_inst[31:25] == 7'b1101000) ||
                            (ifid_inst[31:25] == 7'b1111000));
    wire id_uses_rs1 = d_legal && ((id_opc == OPC_OP) || (id_opc == OPC_OPIMM) ||
                                   (id_opc == OPC_LOAD) || (id_opc == OPC_STORE) ||
                                   (id_opc == OPC_BRANCH) || (id_opc == OPC_JALR) ||
                                   (id_opc == OPC_LOAD_FP) || (id_opc == OPC_STORE_FP) ||
                                   id_csr_reg || id_cvt_from_int);
    wire id_uses_rs2 = d_legal && ((id_opc == OPC_OP) || (id_opc == OPC_STORE) ||
                                   (id_opc == OPC_BRANCH));
    wire [4:0] id_rs1 = id_uses_rs1 ? d_rs1 : 5'd0;
    wire [4:0] id_rs2 = id_uses_rs2 ? d_rs2 : 5'd0;
    wire [4:0] id_frs1 = d_frs1_en ? d_rs1 : 5'd0;
    wire [4:0] id_frs2 = d_frs2_en ? d_rs2 : 5'd0;
    wire [4:0] id_frs3 = d_frs3_en ? d_rs3 : 5'd0;
    wire id_is_f = d_fpu | d_frs1_en | d_frs2_en | d_frs3_en | d_frd_en;

    wire [31:0] rf_rs1_data;
    wire [31:0] rf_rs2_data;
    wire [31:0] rf_frs1_data;
    wire [31:0] rf_frs2_data;
    wire [31:0] rf_frs3_data;
    wire [ 4:0] memwb_rd_w;
    wire [31:0] fp_wb_data;
    wire [ 4:0] fp_wb_addr;
    wire        fp_wb_en;

    // Register file provides two integer operands and three floating-point operands.
    rf #(.BYPASS_EN(BYPASS_EN)) rf_inst (
        .i_clk       (i_clk),
        .i_rst       (i_rst),
        .i_rs1_raddr (id_rs1),
        .o_rs1_rdata (rf_rs1_data),
        .i_rs2_raddr (id_rs2),
        .o_rs2_rdata (rf_rs2_data),
        .i_rd_waddr  (memwb_rd_w),
        .i_rd_wdata  (wb_data),
        .i_frs1_raddr(id_frs1),
        .o_frs1_rdata(rf_frs1_data),
        .i_frs2_raddr(id_frs2),
        .o_frs2_rdata(rf_frs2_data),
        .i_frs3_raddr(id_frs3),
        .o_frs3_rdata(rf_frs3_data),
        .i_frd_wen   (fp_wb_en),
        .i_frd_waddr (fp_wb_addr),
        .i_frd_wdata (fp_wb_data)
    );

    // ID/EX pipeline registers carry decoded control and operand values into execute.
    reg         idex_valid;
    reg  [31:0] idex_pc;
    reg  [31:0] idex_inst;
    reg  [ 4:0] idex_rs1;
    reg  [ 4:0] idex_rs2;
    reg  [31:0] idex_rs1_data;
    reg  [31:0] idex_rs2_data;
    reg  [ 4:0] idex_frs1;
    reg  [ 4:0] idex_frs2;
    reg  [ 4:0] idex_frs3;
    reg  [31:0] idex_frs1_data;
    reg  [31:0] idex_frs2_data;
    reg  [31:0] idex_frs3_data;
    reg  [31:0] idex_imm;
    reg  [ 4:0] idex_rd;
    reg  [ 4:0] idex_frd;
    reg         idex_frd_en;
    reg         idex_is_f;
    reg         idex_legal;
    reg         idex_halt;
    reg         idex_op1_sel;
    reg         idex_op2_sel;
    reg  [ 2:0] idex_alu_opsel;
    reg         idex_alu_sub;
    reg         idex_alu_unsigned;
    reg         idex_alu_arith;
    reg         idex_mext;
    reg         idex_fpu;
    reg         idex_branch;
    reg         idex_jump;
    reg         idex_branch_equal;
    reg         idex_branch_invert;
    reg         idex_ren;
    reg         idex_wen;
    reg  [ 1:0] idex_align;
    reg         idex_memb;
    reg         idex_memh;
    reg         idex_memw;
    reg         idex_memu;
    reg  [ 4:0] idex_rd_sel;
    reg         idex_pc_sel;
    reg         idex_store_fp;

    reg  [ 4:0] exmem_rd;
    reg  [31:0] exmem_wdata;
    reg  [ 4:0] exmem_frd;
    reg         exmem_frd_en;
    reg  [31:0] exmem_frd_wdata;
    reg         exmem_fp_load;
    reg  [ 4:0] memwb_rd;
    reg  [ 4:0] memwb_frd;
    reg         memwb_frd_en;

    // Hazard detection. Destination registers are 0 for bubbles and for
    // instructions that do not write a register.
    wire hz1_ex  = (id_rs1 != 5'd0) & (id_rs1 == idex_rd);
    wire hz2_ex  = (id_rs2 != 5'd0) & (id_rs2 == idex_rd);
    wire hz1_mem = (id_rs1 != 5'd0) & (id_rs1 == exmem_rd);
    wire hz2_mem = (id_rs2 != 5'd0) & (id_rs2 == exmem_rd);
    wire hz1_wb  = (id_rs1 != 5'd0) & (id_rs1 == memwb_rd);
    wire hz2_wb  = (id_rs2 != 5'd0) & (id_rs2 == memwb_rd);

    // With forwarding: only a load followed by a user (store data excepted,
    // it is forwarded in MEM) needs a bubble.
    wire load_use = idex_valid & idex_ren & (idex_rd != 5'd0) &
                    (hz1_ex | (hz2_ex & ~d_dmem_wen));
    // Without RF bypass, a value being written back is not visible in ID yet.
    wire wb_hz = (BYPASS_EN == 0) & (hz1_wb | hz2_wb);
    wire int_dep_hz = (FWD_EN != 0) ? (load_use | wb_hz)
                                    : (hz1_ex | hz2_ex | hz1_mem | hz2_mem | wb_hz);

    // Stall floating-point RAW hazards until the producing instruction reaches WB.
    wire fp_hz_ex = idex_frd_en &&
                    (((id_frs1 == idex_frd) && d_frs1_en) ||
                     ((id_frs2 == idex_frd) && d_frs2_en) ||
                     ((id_frs3 == idex_frd) && d_frs3_en));
    wire fp_hz_mem = exmem_frd_en &&
                     (((id_frs1 == exmem_frd) && d_frs1_en) ||
                      ((id_frs2 == exmem_frd) && d_frs2_en) ||
                      ((id_frs3 == exmem_frd) && d_frs3_en));
    wire fp_hz_wb = (BYPASS_EN == 0) && memwb_frd_en &&
                    (((id_frs1 == memwb_frd) && d_frs1_en) ||
                     ((id_frs2 == memwb_frd) && d_frs2_en) ||
                     ((id_frs3 == memwb_frd) && d_frs3_en));
    
    // Combine integer and floating-point dependency stalls.
    assign dep_stall = ifid_valid & (int_dep_hz | fp_hz_ex | fp_hz_mem | fp_hz_wb);

    wire idex_flush = redirect | ex_halt;

    // Insert bubbles on hazards or flush ID/EX after a redirect or halt.
    always @(posedge i_clk) begin
        if (i_rst) begin
            idex_valid <= 1'b0;
            idex_pc <= 32'b0;
            idex_inst <= NOP;
            idex_rs1 <= 5'd0;
            idex_rs2 <= 5'd0;
            idex_rs1_data <= 32'b0;
            idex_rs2_data <= 32'b0;
            idex_frs1 <= 5'd0;
            idex_frs2 <= 5'd0;
            idex_frs3 <= 5'd0;
            idex_frs1_data <= 32'b0;
            idex_frs2_data <= 32'b0;
            idex_frs3_data <= 32'b0;
            idex_imm <= 32'b0;
            idex_rd <= 5'd0;
            idex_frd <= 5'd0;
            idex_frd_en <= 1'b0;
            idex_is_f <= 1'b0;
            idex_legal <= 1'b1;
            idex_halt <= 1'b0;
            idex_op1_sel <= 1'b0;
            idex_op2_sel <= 1'b0;
            idex_alu_opsel <= 3'b000;
            idex_alu_sub <= 1'b0;
            idex_alu_unsigned <= 1'b0;
            idex_alu_arith <= 1'b0;
            idex_mext <= 1'b0;
            idex_fpu <= 1'b0;
            idex_branch <= 1'b0;
            idex_jump <= 1'b0;
            idex_branch_equal <= 1'b0;
            idex_branch_invert <= 1'b0;
            idex_ren <= 1'b0;
            idex_wen <= 1'b0;
            idex_align <= 2'b00;
            idex_memb <= 1'b0;
            idex_memh <= 1'b0;
            idex_memw <= 1'b0;
            idex_memu <= 1'b0;
            idex_rd_sel <= 5'b00000;
            idex_pc_sel <= 1'b0;
            idex_store_fp <= 1'b0;
        end else if (pipe_stall) begin
            idex_valid <= idex_valid;
        end else if (idex_flush | dep_stall) begin
            idex_valid <= 1'b0;
            idex_rd <= 5'd0;
            idex_frd_en <= 1'b0;
            idex_ren <= 1'b0;
            idex_wen <= 1'b0;
            idex_fpu <= 1'b0;
            idex_mext <= 1'b0;
            idex_halt <= 1'b0;
            idex_branch <= 1'b0;
            idex_jump <= 1'b0;
        end else begin
            idex_valid <= ifid_valid;
            idex_pc <= ifid_pc;
            idex_inst <= ifid_inst;
            idex_rs1 <= id_rs1;
            idex_rs2 <= id_rs2;
            idex_rs1_data <= rf_rs1_data;
            idex_rs2_data <= rf_rs2_data;
            idex_frs1 <= id_frs1;
            idex_frs2 <= id_frs2;
            idex_frs3 <= id_frs3;
            idex_frs1_data <= rf_frs1_data;
            idex_frs2_data <= rf_frs2_data;
            idex_frs3_data <= rf_frs3_data;
            idex_imm <= d_imm;
            idex_rd <= d_rd;
            idex_frd <= d_frd_en ? ifid_inst[11:7] : 5'd0;
            idex_frd_en <= d_frd_en;
            idex_is_f <= id_is_f;
            idex_legal <= d_legal;
            idex_halt <= d_halt;
            idex_op1_sel <= d_op1_sel;
            idex_op2_sel <= d_op2_sel;
            idex_alu_opsel <= d_alu_opsel;
            idex_alu_sub <= d_alu_sub;
            idex_alu_unsigned <= d_alu_unsigned;
            idex_alu_arith <= d_alu_arith;
            idex_mext <= d_mext;
            idex_fpu <= d_fpu;
            idex_branch <= d_branch;
            idex_jump <= d_jump;
            idex_branch_equal <= d_branch_equal;
            idex_branch_invert <= d_branch_invert;
            idex_ren <= d_dmem_ren;
            idex_wen <= d_dmem_wen;
            idex_align <= d_dmem_align;
            idex_memb <= d_dmem_memb;
            idex_memh <= d_dmem_memh;
            idex_memw <= d_dmem_memw;
            idex_memu <= d_dmem_memu;
            idex_rd_sel <= d_rd_sel;
            idex_pc_sel <= d_pc_sel;
            idex_store_fp <= (id_opc == OPC_STORE_FP);
        end
    end

    // ------------------------------------------------------------------
    // EX
    // ------------------------------------------------------------------
    // Forward integer results from EX/MEM or MEM/WB when dependencies are detected.
    wire fwd1_exmem = (FWD_EN != 0) & (exmem_rd != 5'd0) & (exmem_rd == idex_rs1);
    wire fwd1_memwb = (FWD_EN != 0) & (memwb_rd != 5'd0) & (memwb_rd == idex_rs1);
    wire fwd2_exmem = (FWD_EN != 0) & (exmem_rd != 5'd0) & (exmem_rd == idex_rs2);
    wire fwd2_memwb = (FWD_EN != 0) & (memwb_rd != 5'd0) & (memwb_rd == idex_rs2);

    wire [31:0] ex_rs1 = fwd1_exmem ? exmem_wdata :
                         fwd1_memwb ? wb_data : idex_rs1_data;
    wire [31:0] ex_rs2 = fwd2_exmem ? exmem_wdata :
                         fwd2_memwb ? wb_data : idex_rs2_data;
    wire [31:0] ex_op1 = idex_op1_sel ? idex_pc : ex_rs1;
    wire [31:0] ex_op2 = idex_op2_sel ? idex_imm : ex_rs2;

    wire [31:0] alu_result;
    wire alu_eq;
    wire alu_slt;
    wire alu_busy;
    wire [31:0] fpu_fp_result;
    wire [31:0] fpu_int_result;
    wire [4:0] fpu_fflags;
    wire fpu_busy;
    wire fpu_rm_trap;
    wire unit_advance = idex_valid & ~pipe_stall;

    // Integer ALU executes RV32I operations and RV32M multiply/divide instructions.
    alu alu_inst (
        .i_clk(i_clk),
        .i_rst(i_rst),
        .i_opsel(idex_alu_opsel),
        .i_sub(idex_alu_sub),
        .i_unsigned(idex_alu_unsigned),
        .i_arith(idex_alu_arith),
        .i_mext(idex_mext),
        .i_advance(unit_advance),
        .i_op1(ex_op1),
        .i_op2(ex_op2),
        .o_result(alu_result),
        .o_eq(alu_eq),
        .o_slt(alu_slt),
        .o_busy(alu_busy)
    );

    // Floating-point unit executes RV32F arithmetic, conversions, compares, and CSR operations.
    fpu fpu_inst (
        .i_clk(i_clk),
        .i_rst(i_rst),
        .i_inst(idex_inst),
        .i_valid(idex_valid & idex_fpu),
        .i_advance(unit_advance),
        .i_frs1(idex_frs1_data),
        .i_frs2(idex_frs2_data),
        .i_frs3(idex_frs3_data),
        .i_xrs1(ex_rs1),
        .o_fp_result(fpu_fp_result),
        .o_int_result(fpu_int_result),
        .o_fflags(fpu_fflags),
        .o_busy(fpu_busy),
        .o_rm_trap(fpu_rm_trap)
    );

    // Stall the entire pipeline while the ALU or FPU reports a multi-cycle operation.
    assign ex_stall = idex_valid & (alu_busy | fpu_busy);

    // Evaluate branch conditions and calculate branch or jump targets.
    wire br_raw = idex_branch_equal ? alu_eq : alu_slt;
    wire br_cond = idex_branch_invert ? ~br_raw : br_raw;
    wire br_taken = idex_branch & br_cond;
    wire [31:0] ex_pc4 = idex_pc + 32'd4;
    wire [31:0] ex_pc_imm = idex_pc + idex_imm;
    wire [31:0] ex_jalr = {alu_result[31:1], 1'b0};
    wire [31:0] ex_target = idex_pc_sel ? ex_jalr : ex_pc_imm;

    // A taken branch/jump to a non word-aligned target traps (continues at
    // pc+4 with no side effects).
    wire ex_take = br_taken | idex_jump;
    wire ex_tgt_mis = ex_take & (ex_target[1:0] != 2'b00);
    wire ex_redirect = idex_valid & ex_take & ~ex_tgt_mis;
    wire [31:0] ex_next_pc = ex_redirect ? ex_target : ex_pc4;

    assign redirect = ex_redirect;
    assign redirect_target = ex_target;
    assign ex_halt = idex_valid & idex_halt;

    // Detect taken control transfers and trap on misaligned targets.
    wire [1:0] ex_off = alu_result[1:0];
    wire ex_mem_active = idex_ren | idex_wen;
    wire ex_misaligned = ex_mem_active & ((ex_off & idex_align) != 2'b00);
    wire ex_trap = ~idex_legal | ex_misaligned | ex_tgt_mis | fpu_rm_trap;

    wire [3:0] mask_byte = (ex_off == 2'b00) ? 4'b0001 :
                           (ex_off == 2'b01) ? 4'b0010 :
                           (ex_off == 2'b10) ? 4'b0100 : 4'b1000;
    wire [3:0] mask_half = ex_off[1] ? 4'b1100 : 4'b0011;
    wire [3:0] ex_mask = idex_memb ? mask_byte :
                         idex_memh ? mask_half :
                         idex_memw ? 4'b1111 : 4'b0000;

    // Detect misaligned data accesses and generate byte-lane masks.
    wire [31:0] ex_rd_val = idex_rd_sel[4] ? fpu_int_result :
                            idex_rd_sel[2] ? ex_pc4 :
                            idex_rd_sel[1] ? idex_imm : alu_result;

    // Select the value that will eventually write the integer destination register.
    reg         exmem_valid;
    reg  [31:0] exmem_pc;
    reg  [31:0] exmem_inst;
    reg  [31:0] exmem_next_pc;
    reg         exmem_trap;
    reg         exmem_halt;
    reg  [ 4:0] exmem_rs1;
    reg  [31:0] exmem_rs1_data;
    reg  [ 4:0] exmem_rs2;
    reg  [31:0] exmem_rs2_data;
    reg  [ 4:0] exmem_frs1;
    reg  [31:0] exmem_frs1_data;
    reg  [ 4:0] exmem_frs2;
    reg  [31:0] exmem_frs2_data;
    reg  [ 4:0] exmem_frs3;
    reg  [31:0] exmem_frs3_data;
    reg         exmem_is_f;
    reg  [ 4:0] exmem_fflags;
    reg  [31:0] exmem_alu;
    reg         exmem_is_load;
    reg         exmem_ren;
    reg         exmem_wen;
    reg  [ 3:0] exmem_mask;
    reg         exmem_memb;
    reg         exmem_memh;
    reg         exmem_memu;
    reg         exmem_store_fp;

    // EX/MEM pipeline registers carry execution results into the memory stage.
    always @(posedge i_clk) begin
        if (i_rst) begin
            exmem_valid <= 1'b0;
            exmem_pc <= 32'b0;
            exmem_inst <= NOP;
            exmem_next_pc <= 32'b0;
            exmem_trap <= 1'b0;
            exmem_halt <= 1'b0;
            exmem_rs1 <= 5'd0;
            exmem_rs1_data <= 32'b0;
            exmem_rs2 <= 5'd0;
            exmem_rs2_data <= 32'b0;
            exmem_frs1 <= 5'd0;
            exmem_frs1_data <= 32'b0;
            exmem_frs2 <= 5'd0;
            exmem_frs2_data <= 32'b0;
            exmem_frs3 <= 5'd0;
            exmem_frs3_data <= 32'b0;
            exmem_rd <= 5'd0;
            exmem_wdata <= 32'b0;
            exmem_frd <= 5'd0;
            exmem_frd_en <= 1'b0;
            exmem_frd_wdata <= 32'b0;
            exmem_fp_load <= 1'b0;
            exmem_is_f <= 1'b0;
            exmem_fflags <= 5'b0;
            exmem_alu <= 32'b0;
            exmem_is_load <= 1'b0;
            exmem_ren <= 1'b0;
            exmem_wen <= 1'b0;
            exmem_mask <= 4'b0;
            exmem_memb <= 1'b0;
            exmem_memh <= 1'b0;
            exmem_memu <= 1'b0;
            exmem_store_fp <= 1'b0;
        end else if (pipe_stall) begin
            exmem_valid <= exmem_valid;
        end else begin
            exmem_valid <= idex_valid;
            exmem_pc <= idex_pc;
            exmem_inst <= idex_inst;
            exmem_next_pc <= ex_next_pc;
            exmem_trap <= ex_trap;
            exmem_halt <= idex_halt;
            exmem_rs1 <= idex_rs1;
            exmem_rs1_data <= ex_rs1;
            exmem_rs2 <= idex_rs2;
            exmem_rs2_data <= ex_rs2;
            exmem_frs1 <= idex_frs1;
            exmem_frs1_data <= idex_frs1_data;
            exmem_frs2 <= idex_frs2;
            exmem_frs2_data <= idex_frs2_data;
            exmem_frs3 <= idex_frs3;
            exmem_frs3_data <= idex_frs3_data;
            exmem_rd <= ex_trap ? 5'd0 : idex_rd;
            exmem_wdata <= ex_rd_val;
            exmem_frd <= ex_trap ? 5'd0 : idex_frd;
            exmem_frd_en <= idex_frd_en & ~ex_trap;
            exmem_frd_wdata <= fpu_fp_result;
            exmem_fp_load <= idex_frd_en & idex_ren & ~ex_trap;
            exmem_is_f <= idex_is_f;
            exmem_fflags <= fpu_fflags;
            exmem_alu <= alu_result;
            exmem_is_load <= idex_rd_sel[3];
            exmem_ren <= idex_ren & ~ex_trap;
            exmem_wen <= idex_wen & ~ex_trap;
            exmem_mask <= ex_mask;
            exmem_memb <= idex_memb;
            exmem_memh <= idex_memh;
            exmem_memu <= idex_memu;
            exmem_store_fp <= idex_store_fp;
        end
    end

    // ------------------------------------------------------------------
    // MEM
    // ------------------------------------------------------------------
    // Forward store data from WB when the store depends on a recent integer result.
    wire mem_fwd_rs2 = (FWD_EN != 0) & (exmem_rs2 != 5'd0) &
                       (memwb_rd != 5'd0) & (exmem_rs2 == memwb_rd);
    wire [31:0] mem_rs2 = mem_fwd_rs2 ? wb_data : exmem_rs2_data;
    
    // Select integer or floating-point store data and align it within the memory word.    
    wire [31:0] mem_store_data = exmem_store_fp ? exmem_frs2_data : mem_rs2;
    wire [1:0] mem_off = exmem_alu[1:0];
    wire [31:0] mem_wdata = (mem_off == 2'b00) ? mem_store_data :
                            (mem_off == 2'b01) ? {mem_store_data[23:0], 8'b0} :
                            (mem_off == 2'b10) ? {mem_store_data[15:0], 16'b0} :
                                                {mem_store_data[7:0], 24'b0};
    wire [31:0] mem_addr = {exmem_alu[31:2], 2'b00};

    // Write every dirty line back when the final ebreak reaches MEM, so
    // main memory holds the final data when the program halts.
    wire mem_flush = exmem_valid & exmem_halt & ~exmem_trap;

    cache #(
        .EVICT_POLICY(EVICT_POLICY),
        .NUM_WAYS(NUM_WAYS),
        .CACHE_SIZE(CACHE_SIZE),
        .BLOCK_SIZE(BLOCK_SIZE),
        .PREFETCH_EN(PREFETCH_EN)

    // Data cache handles integer and floating-point loads and stores.
    ) dcache (
        .i_clk(i_clk),
        .i_rst(i_rst),
        .i_ren(exmem_ren & ~ex_stall),
        .i_wen(exmem_wen & ~ex_stall),
        .i_addr(mem_addr),
        .i_mask(exmem_mask),
        .i_wdata(mem_wdata),
        .i_flush(mem_flush),
        .o_ready(dc_ready),
        .o_rdata(dc_rdata),
        .o_mem_rd(o_dmem_rd),
        .o_mem_rd_addr(o_dmem_rd_addr),
        .i_mem_valid(i_dmem_valid),
        .i_mem_rd_data(i_dmem_rd_data),
        .o_mem_wr(o_dmem_wr),
        .o_mem_wr_addr(o_dmem_wr_addr),
        .o_mem_wr_data(o_dmem_wr_data),
        .o_mem_wr_be(o_dmem_wr_be)
    );

    // MEM/WB pipeline registers carry load results and retire information into writeback.
    reg         memwb_valid;
    reg  [31:0] memwb_pc;
    reg  [31:0] memwb_inst;
    reg  [31:0] memwb_next_pc;
    reg         memwb_trap;
    reg         memwb_halt;
    reg  [ 4:0] memwb_rs1;
    reg  [31:0] memwb_rs1_data;
    reg  [ 4:0] memwb_rs2;
    reg  [31:0] memwb_rs2_data;
    reg  [ 4:0] memwb_frs1;
    reg  [31:0] memwb_frs1_data;
    reg  [ 4:0] memwb_frs2;
    reg  [31:0] memwb_frs2_data;
    reg  [ 4:0] memwb_frs3;
    reg  [31:0] memwb_frs3_data;
    reg         memwb_is_f;
    reg  [ 4:0] memwb_fflags;
    reg  [31:0] memwb_wdata;
    reg         memwb_is_load;
    reg         memwb_fp_load;
    reg  [31:0] memwb_frd_wdata;
    reg  [ 1:0] memwb_off;
    reg         memwb_memb;
    reg         memwb_memh;
    reg         memwb_memu;
    reg  [31:0] memwb_dmem_addr;
    reg         memwb_dmem_ren;
    reg         memwb_dmem_wen;
    reg  [ 3:0] memwb_dmem_mask;
    reg  [31:0] memwb_dmem_wdata;
    reg  [31:0] memwb_dmem_rdata;

    // Save memory results and pipeline state for final writeback and retirement.
    always @(posedge i_clk) begin
        if (i_rst) begin
            memwb_valid <= 1'b0;
            memwb_pc <= 32'b0;
            memwb_inst <= NOP;
            memwb_next_pc <= 32'b0;
            memwb_trap <= 1'b0;
            memwb_halt <= 1'b0;
            memwb_rs1 <= 5'd0;
            memwb_rs1_data <= 32'b0;
            memwb_rs2 <= 5'd0;
            memwb_rs2_data <= 32'b0;
            memwb_frs1 <= 5'd0;
            memwb_frs1_data <= 32'b0;
            memwb_frs2 <= 5'd0;
            memwb_frs2_data <= 32'b0;
            memwb_frs3 <= 5'd0;
            memwb_frs3_data <= 32'b0;
            memwb_rd <= 5'd0;
            memwb_frd <= 5'd0;
            memwb_frd_en <= 1'b0;
            memwb_is_f <= 1'b0;
            memwb_fflags <= 5'b0;
            memwb_wdata <= 32'b0;
            memwb_is_load <= 1'b0;
            memwb_fp_load <= 1'b0;
            memwb_frd_wdata <= 32'b0;
            memwb_off <= 2'b0;
            memwb_memb <= 1'b0;
            memwb_memh <= 1'b0;
            memwb_memu <= 1'b0;
            memwb_dmem_addr <= 32'b0;
            memwb_dmem_ren <= 1'b0;
            memwb_dmem_wen <= 1'b0;
            memwb_dmem_mask <= 4'b0;
            memwb_dmem_wdata <= 32'b0;
            memwb_dmem_rdata <= 32'b0;
        end else if (pipe_stall) begin
            memwb_valid <= memwb_valid;
        end else begin
            memwb_valid <= exmem_valid;
            memwb_pc <= exmem_pc;
            memwb_inst <= exmem_inst;
            memwb_next_pc <= exmem_next_pc;
            memwb_trap <= exmem_trap;
            memwb_halt <= exmem_halt;
            memwb_rs1 <= exmem_rs1;
            memwb_rs1_data <= exmem_rs1_data;
            memwb_rs2 <= exmem_rs2;
            memwb_rs2_data <= mem_rs2;
            memwb_frs1 <= exmem_frs1;
            memwb_frs1_data <= exmem_frs1_data;
            memwb_frs2 <= exmem_frs2;
            memwb_frs2_data <= exmem_frs2_data;
            memwb_frs3 <= exmem_frs3;
            memwb_frs3_data <= exmem_frs3_data;
            memwb_rd <= exmem_rd;
            memwb_frd <= exmem_frd;
            memwb_frd_en <= exmem_frd_en;
            memwb_is_f <= exmem_is_f;
            memwb_fflags <= exmem_fflags;
            memwb_wdata <= exmem_wdata;
            memwb_is_load <= exmem_is_load;
            memwb_fp_load <= exmem_fp_load;
            memwb_frd_wdata <= exmem_frd_wdata;
            memwb_off <= mem_off;
            memwb_memb <= exmem_memb;
            memwb_memh <= exmem_memh;
            memwb_memu <= exmem_memu;
            memwb_dmem_addr <= mem_addr;
            memwb_dmem_ren <= exmem_ren;
            memwb_dmem_wen <= exmem_wen;
            memwb_dmem_mask <= exmem_mask;
            memwb_dmem_wdata <= mem_wdata;
            memwb_dmem_rdata <= dc_rdata;
        end
    end

    // ------------------------------------------------------------------
    // WB
    // ------------------------------------------------------------------
    // Extract and sign- or zero-extend byte and half-word load results.    
    wire [7:0] load_byte = (memwb_off == 2'b00) ? memwb_dmem_rdata[7:0] :
                           (memwb_off == 2'b01) ? memwb_dmem_rdata[15:8] :
                           (memwb_off == 2'b10) ? memwb_dmem_rdata[23:16] :
                                                 memwb_dmem_rdata[31:24];
    wire [15:0] load_half = memwb_off[1] ? memwb_dmem_rdata[31:16] : memwb_dmem_rdata[15:0];
    wire [31:0] load_byte_ext = memwb_memu ? {24'b0, load_byte} : {{24{load_byte[7]}}, load_byte};
    wire [31:0] load_half_ext = memwb_memu ? {16'b0, load_half} : {{16{load_half[15]}}, load_half};
    wire [31:0] load_data = memwb_memb ? load_byte_ext :
                            memwb_memh ? load_half_ext : memwb_dmem_rdata;

    // Select the final value written to the integer register file.
    assign wb_data = memwb_is_load ? load_data : memwb_wdata;
    assign memwb_rd_w = (memwb_valid & ~memwb_trap & ~pipe_stall) ? memwb_rd : 5'd0;
    
    // Select the final value written to the floating-point register file.    
    assign fp_wb_data = memwb_fp_load ? memwb_dmem_rdata : memwb_frd_wdata;
    assign fp_wb_addr = memwb_frd;
    assign fp_wb_en = memwb_valid & memwb_frd_en & ~memwb_trap & ~pipe_stall;

    // An instruction held in WB by a freeze retires only on its first cycle.
    assign o_retire_valid = memwb_valid & ~pipe_stall & ~i_rst;
    assign o_retire_inst = memwb_inst;
    assign o_retire_trap = memwb_trap;
    assign o_retire_halt = memwb_halt;
    assign o_retire_rs1_raddr = memwb_rs1;
    assign o_retire_rs1_rdata = memwb_rs1_data;
    assign o_retire_rs2_raddr = memwb_rs2;
    assign o_retire_rs2_rdata = memwb_rs2_data;
    assign o_retire_rd_waddr = memwb_rd;
    assign o_retire_rd_wdata = wb_data;
    assign o_retire_pc = memwb_pc;
    assign o_retire_next_pc = memwb_next_pc;
    assign o_retire_dmem_addr = memwb_dmem_addr;
    assign o_retire_dmem_ren = memwb_dmem_ren;
    assign o_retire_dmem_wen = memwb_dmem_wen;
    assign o_retire_dmem_mask = memwb_dmem_mask;
    assign o_retire_dmem_wdata = memwb_dmem_wdata;
    assign o_retire_dmem_rdata = memwb_dmem_rdata;

    // Report floating-point operands, destination, and accrued exception flags at retirement.
    assign o_retire_frs1_raddr = memwb_frs1;
    assign o_retire_frs1_raddr = memwb_frs1;
    assign o_retire_frs1_rdata = memwb_frs1_data;
    assign o_retire_frs2_raddr = memwb_frs2;
    assign o_retire_frs2_rdata = memwb_frs2_data;
    assign o_retire_frs3_raddr = memwb_frs3;
    assign o_retire_frs3_rdata = memwb_frs3_data;
    assign o_retire_frd_wen = memwb_frd_en & ~memwb_trap;
    assign o_retire_frd_waddr = memwb_frd;
    assign o_retire_frd_wdata = fp_wb_data;
    assign o_retire_fflags = memwb_fflags;

endmodule

`default_nettype wire
