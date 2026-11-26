`default_nettype none

// Keep your phase 6 PC, IF/ID, decoder, imm, register file and FPU here. EX
// through WB are replaced by the Tomasulo-style backend (ROB, RS, RAT, CDB,
// LSU) described in `documentation/phase_7.pdf`.
module hart #(
    // After reset, the program counter (PC) should be initialized to this
    // address and start executing instructions from there.
    parameter RESET_ADDR = 32'h00400000,
    // When set, register file bypassing is enabled.
    parameter BYPASS_EN = 0,
    // Data cache configuration. Pass EVICT_POLICY, NUM_WAYS, CACHE_SIZE,
    // BLOCK_SIZE and PREFETCH_EN down to your phase 5 data cache.
    // WRITE_ALLOCATE = 0 is the phase 5 write policy (write-back on a hit,
    // write-through with no allocate on a miss), which your cache already
    // implements, so it needs no such parameter.
    parameter EVICT_POLICY   = 0,
    parameter NUM_WAYS       = 1,
    parameter CACHE_SIZE     = 16,
    parameter BLOCK_SIZE     = 128,
    parameter PREFETCH_EN    = 0,
    parameter WRITE_ALLOCATE = 0
) (
    // Global clock.
    input  wire        i_clk,
    // Synchronous active-high reset.
    input  wire        i_rst,
    // Instruction fetch goes through a read only instruction memory (imem)
    // port. The port accepts a 32-bit address (e.g. from the program counter)
    // per cycle and combinationally returns a 32-bit instruction word, as in
    // phase 4. Only the data side goes through a cache in this phase.
    //
    // 32-bit read address for the instruction memory. This is expected to be
    // 4 byte aligned - that is, the two LSBs should be zero.
    output wire [31:0] o_imem_raddr,
    // Instruction word fetched from memory, available on the same cycle.
    input  wire [31:0] i_imem_rdata,
    // Main memory port behind your data cache, one block (BLOCK_SIZE bytes)
    // per transfer, against a main memory with a fixed delay:
    //  * o_mem_rd is a one-cycle request for the line at o_mem_rd_addr
    //    (line aligned); i_mem_valid is high for one cycle when that line
    //    is on i_mem_rd_data. Requests are answered in order.
    //  * o_mem_wr is a one-cycle line write; o_mem_wr_be has one bit per
    //    byte (all ones for a dirty write-back, only the stored bytes for a
    //    write-through).
    //  * i_mem_ready is high when main memory can take a request. Your
    //    phase 5 cache has no such input; it can stay unused.
    input  wire                        i_mem_ready,
    input  wire                        i_mem_valid,
    input  wire [BLOCK_SIZE*8-1:0]     i_mem_rd_data,
    output wire                        o_mem_rd,
    output wire                        o_mem_wr,
    output wire [31:0]                 o_mem_rd_addr,
    output wire [31:0]                 o_mem_wr_addr,
    output wire [BLOCK_SIZE*8-1:0]     o_mem_wr_data,
    output wire [BLOCK_SIZE-1:0]       o_mem_wr_be,
    // The output `retire` interface is used to signal to the testbench that
    // the CPU has completed and retired an instruction. A single cycle
    // implementation will assert this every cycle; however, a pipelined
    // implementation that needs to stall (due to internal hazards or waiting
    // on memory accesses) will not assert the signal on cycles where no
    // instruction commits from the ROB head.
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
    // The first source operand the instruction being retired actually used
    // (the value captured at issue, or when its producer completed on the
    // CDB). If rs1 is 5'd0, this should also be 32'd0.
    output wire [31:0] o_retire_rs1_rdata,
    // The second source operand the instruction being retired actually used
    // (the value captured at issue, or when its producer completed on the
    // CDB). If rs2 is 5'd0, this should also be 32'd0.
    output wire [31:0] o_retire_rs2_rdata,
    // The destination register address written by the instruction being
    // retired. If the instruction does not write to a register (like `sw`),
    // this should be 5'd0.
    output wire [ 4:0] o_retire_rd_waddr,
    // The destination register data written to the register file when this
    // instruction commits. If rd is 5'd0, this field is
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
    // The `complete` interface reports each result broadcast on the common
    // data bus (CDB). See "Complete interface" in `documentation/phase_7.pdf`.
    //
    // Asserted on a cycle with a CDB broadcast. At most one per cycle. If
    // this is not asserted, the other complete signals are don't cares.
    // Pulse only on a CDB grant; stores, ebreak/illegal and misaligned traps
    // never pulse it.
    output wire        o_complete_valid,
    // ROB tag of the completing instruction.
    output wire [ 2:0] o_complete_tag,
    // Architectural rd of the completing instruction (5'd0 if it writes no
    // register).
    output wire [ 4:0] o_complete_rd,
    // Value on the CDB (ALU result, load data, or link address).
    output wire [31:0] o_complete_value,
    // PC of the completing instruction.
    output wire [31:0] o_complete_pc,
    // F extension retire fields. The floating-point source registers read
    // by the instruction being retired (addresses are the instruction's rs1,
    // rs2 and rs3 fields) and their values; they are only meaningful for
    // instructions that read them.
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

);


    // Eight-entry in-order retirement queue. Operand waits live in RS/LSU,
    // while the ROB holds architectural trace metadata and completed values.
    reg [2:0] head, tail;
    reg [3:0] count;
    reg [7:0] done, trapped;
    reg [31:0] inst [0:7], pcs [0:7], next_pc [0:7], result [0:7];
    reg [159:0] operands [0:7];
    reg [24:0] src_addr [0:7];
    reg [4:0] rd [0:7], frd [0:7], flags [0:7];
    reg [7:0] fp_write, is_store, is_load, is_halt, is_csr;
    reg [31:0] imm_value [0:7];
    reg [12:0] ctrl [0:7];
    reg [31:0] mem_addr [0:7], mem_wdata [0:7], mem_rdata [0:7];
    reg [3:0] mem_mask [0:7];
    reg [7:0] fcsr;
    wire issue, commit, cdb_valid;
    wire [2:0] cdb_tag;
    wire [31:0] cdb_value;
    wire cdb_trap;
    wire [4:0] cdb_flags;
    wire redirect;
    wire [31:0] redirect_pc;
    reg ctrl_inflight, csr_inflight, halt_lock, mem_guard;
    reg recovering;
    wire recovery_done = recovering && (count == 4'd0);
    wire control_resolve;
    wire [2:0] branch_age;
    wire [7:0] squash;
    reg [7:0] rob_live;
    reg [31:0] predicted_next [0:7];
    reg [31:0] ifid_predicted_next;
    reg [31:0] pc;
    reg [1:0] bht [0:63];
    // Two outcomes of local history distinguish alternating branch behavior.
    // Untrained history patterns fall back to the existing bimodal predictor.
    reg [1:0] local_history [0:63];
    reg [1:0] pattern_counter [0:255];
    reg [255:0] pattern_valid;
    reg [7:0] prediction_index [0:7];
    reg [7:0] ifid_prediction_index;
    wire [7:0] fetch_prediction_index = {pc[7:2],local_history[pc[7:2]]};
    wire predicted_direction = pattern_valid[fetch_prediction_index] ?
        pattern_counter[fetch_prediction_index][1] : bht[pc[7:2]][1];
    reg [63:0] btb_valid;
    reg [23:0] btb_tag [0:63];
    reg [31:0] btb_target [0:63];
    reg ifid_valid;
    reg [31:0] ifid_pc, ifid_inst;
    assign o_imem_raddr = pc;
    // Predict from fetch. Direct JAL needs no history; conditional branches
    // use a 64-entry two-bit table and tagged target buffer. JALR uses the BTB.
    wire fetch_btb_hit = btb_valid[pc[7:2]] && (btb_tag[pc[7:2]] == pc[31:8]);
    wire [31:0] fetch_j_offset = {{11{i_imem_rdata[31]}},i_imem_rdata[31],
        i_imem_rdata[19:12],i_imem_rdata[20],i_imem_rdata[30:21],1'b0};
    wire fetch_jal = i_imem_rdata[6:0] == 7'h6f;
    wire fetch_conditional = i_imem_rdata[6:0] == 7'h63;
    wire fetch_indirect = (i_imem_rdata[6:0] == 7'h67) && (i_imem_rdata[14:12] == 3'd0);
    wire predict_taken = fetch_jal || (fetch_btb_hit &&
        (fetch_indirect || (fetch_conditional && predicted_direction)));
    wire [31:0] predicted_target = fetch_jal ? pc+fetch_j_offset : btb_target[pc[7:2]];
    wire [31:0] fetch_next_pc = (predict_taken && (predicted_target[1:0] == 2'b00)) ?
        predicted_target : pc+32'd4;
    wire front_hold = csr_inflight || halt_lock || mem_guard || recovering;
    wire id_hold = ifid_valid && !issue;
    always @(posedge i_clk) begin
        if (i_rst) begin
            pc <= RESET_ADDR;
            ifid_valid <= 1'b0;
            ifid_pc <= RESET_ADDR;
            ifid_inst <= 32'h00000013;
            ifid_predicted_next <= RESET_ADDR+32'd4;
            ifid_prediction_index <= 8'd0;
        end else if (redirect) begin
            pc <= redirect_pc;
            ifid_valid <= 1'b0;
        end else if (!id_hold && !front_hold) begin
            pc <= fetch_next_pc;
            ifid_valid <= 1'b1;
            ifid_pc <= pc;
            ifid_inst <= i_imem_rdata;
            ifid_predicted_next <= fetch_next_pc;
            ifid_prediction_index <= fetch_prediction_index;
        end else if (issue) ifid_valid <= 1'b0;
    end

    localparam [6:0] OPC_JALR=7'h67, OPC_BRANCH=7'h63,
        OPC_LOAD=7'h03, OPC_STORE=7'h23, OPC_OPIMM=7'h13,
        OPC_OP=7'h33, OPC_LOAD_FP=7'h07, OPC_STORE_FP=7'h27,
        OPC_OP_FP=7'h53, OPC_SYSTEM=7'h73;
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


    wire d_csr = d_legal && (id_opc == OPC_SYSTEM) && !d_halt;
    wire d_mem = d_dmem_ren || d_dmem_wen;
    wire issue_needs_rm = (id_opc != OPC_OP_FP) ||
        (ifid_inst[31:25] == 7'h00) || (ifid_inst[31:25] == 7'h04) ||
        (ifid_inst[31:25] == 7'h08) || (ifid_inst[31:25] == 7'h0c) ||
        (ifid_inst[31:25] == 7'h2c) || (ifid_inst[31:25] == 7'h60) ||
        (ifid_inst[31:25] == 7'h68);
    wire issue_rm_trap = d_fpu && !d_csr && issue_needs_rm &&
        (ifid_inst[14:12] == 3'b111) && (fcsr[7:5] > 3'd4);
    wire d_fp = d_fpu && !d_csr && !issue_rm_trap;
    wire d_int = d_legal && !d_halt && !d_mem && !d_fp && !issue_rm_trap;
    wire int_full, fp_full, ls_full;
    // At most one unresolved control instruction. Pure arithmetic can issue
    // speculatively; memory, CSR, trap and halt instructions wait for resolution.
    wire speculation_barrier = ctrl_inflight && !control_resolve &&
        (d_branch || d_jump || d_mem || d_csr || d_halt || !d_legal || issue_rm_trap);
    assign issue = ifid_valid && !i_rst && !front_hold && !redirect && !speculation_barrier &&
                   (count < 4'd8) && (!d_csr || (count == 4'd0)) &&
                   (!d_int || !int_full) && (!d_fp || !fp_full) && (!d_mem || !ls_full);
    wire [31:0] rf_value [0:4];
    wire [4:0] map_busy;
    wire [2:0] map_tag [0:4];
    wire [159:0] issue_values;
    wire [14:0] issue_q;
    wire [4:0] issue_wait;
    wire [4:0] source_used = {d_frs3_en,d_frs2_en,d_frs1_en,id_uses_rs2,id_uses_rs1};
    wire [4:0] commit_rd = (commit && !trapped[head]) ? rd[head] : 5'd0;
    wire commit_fp = commit && !trapped[head] && fp_write[head];
    rf #(.BYPASS_EN(0)) registers (
        .i_clk(i_clk), .i_rst(i_rst),
        .i_rs1_raddr(id_rs1), .o_rs1_rdata(rf_value[0]),
        .i_rs2_raddr(id_rs2), .o_rs2_rdata(rf_value[1]),
        .i_rd_waddr(commit_rd), .i_rd_wdata(result[head]),
        .i_frs1_raddr(id_frs1), .o_frs1_rdata(rf_value[2]),
        .i_frs2_raddr(id_frs2), .o_frs2_rdata(rf_value[3]),
        .i_frs3_raddr(id_frs3), .o_frs3_rdata(rf_value[4]),
        .i_frd_wen(commit_fp), .i_frd_waddr(frd[head]), .i_frd_wdata(result[head])
    );
    rat #(.TAG_W(3), .ZERO_REG(1)) int_rat (
        .i_clk(i_clk), .i_rst(i_rst || recovery_done),
        .i_rs1_addr(id_rs1), .o_rs1_busy(map_busy[0]), .o_rs1_tag(map_tag[0]),
        .i_rs2_addr(id_rs2), .o_rs2_busy(map_busy[1]), .o_rs2_tag(map_tag[1]),
        .i_rs3_addr(5'd0), .o_rs3_busy(), .o_rs3_tag(),
        .i_alloc_en(issue && !issue_rm_trap && (d_rd != 5'd0)), .i_alloc_rd(d_rd), .i_alloc_tag(tail),
        .i_commit_en(commit), .i_commit_rd(rd[head]), .i_commit_tag(head)
    );
    rat #(.TAG_W(3), .ZERO_REG(0)) fp_rat (
        .i_clk(i_clk), .i_rst(i_rst || recovery_done),
        .i_rs1_addr(id_frs1), .o_rs1_busy(map_busy[2]), .o_rs1_tag(map_tag[2]),
        .i_rs2_addr(id_frs2), .o_rs2_busy(map_busy[3]), .o_rs2_tag(map_tag[3]),
        .i_rs3_addr(id_frs3), .o_rs3_busy(map_busy[4]), .o_rs3_tag(map_tag[4]),
        .i_alloc_en(issue && d_frd_en && !issue_rm_trap), .i_alloc_rd(ifid_inst[11:7]), .i_alloc_tag(tail),
        .i_commit_en(commit && fp_write[head]), .i_commit_rd(frd[head]), .i_commit_tag(head)
    );
    genvar op;
    generate for (op=0; op<5; op=op+1) begin : resolve
        wire forwarded = cdb_valid && (cdb_tag == map_tag[op]);
        wire available = done[map_tag[op]] || forwarded;
        assign issue_q[3*op +: 3] = map_tag[op];
        assign issue_wait[op] = source_used[op] && map_busy[op] && !available;
        assign issue_values[32*op +: 32] = !source_used[op] ? 32'd0 :
            !map_busy[op] ? rf_value[op] :
            forwarded ? cdb_value : result[map_tag[op]];
    end endgenerate

    wire iq_base_ready, iq_valid, iq_ready0, iq_ready1, iq_take0, iq_take1;
    wire [2:0] iq_tag0, iq_tag1;
    wire [159:0] iq_v0, iq_v1;
    // Integer reservation stations: operand storage, CDB wakeup, and age selection.
    generate if (1) begin : iq
        localparam SLOTS = 4;
        localparam ORDERED = 0;
        reg [SLOTS-1:0] used;
        reg [2:0] tags [0:SLOTS-1];
        wire [SLOTS-1:0] ready, base_wait;
        wire [159:0] values [0:SLOTS-1];
        wire [2:0] age [0:SLOTS-1];
        wire [SLOTS:0] free_found, found0, found1;
        wire [2:0] free_idx [0:SLOTS];
        wire [2:0] pick0 [0:SLOTS];
        wire [2:0] pick1 [0:SLOTS];
        assign free_found[0] = 1'b0;
        assign free_idx[0] = 3'd0;
        assign found0[0] = 1'b0;
        assign found1[0] = 1'b0;
        assign pick0[0] = 3'd0;
        assign pick1[0] = 3'd0;
        assign int_full = &used;
        assign iq_valid = found0[SLOTS];
        assign iq_base_ready = found0[SLOTS] && !base_wait[pick0[SLOTS]];
        assign iq_ready0 = found0[SLOTS] && ready[pick0[SLOTS]];
        assign iq_ready1 = found1[SLOTS] && ready[pick1[SLOTS]];
        assign iq_tag0 = tags[pick0[SLOTS]];
        assign iq_tag1 = tags[pick1[SLOTS]];
        assign iq_v0 = values[pick0[SLOTS]];
        assign iq_v1 = values[pick1[SLOTS]];
        genvar s, p;
        for (s=0; s<SLOTS; s=s+1) begin : slot
            localparam [2:0] SID = s;
            wire allocate = (issue && d_int) && !int_full && (free_idx[SLOTS] == SID);
            wire release_entry = (iq_take0 && found0[SLOTS] && (pick0[SLOTS] == SID)) ||
                                 (iq_take1 && found1[SLOTS] && (pick1[SLOTS] == SID));
            wire [4:0] waiting;
            assign ready[s] = !(|waiting);
            assign base_wait[s] = waiting[0];
            assign age[s] = tags[s] - head;
            assign free_found[s+1] = free_found[s] || !used[s];
            assign free_idx[s+1] = (!free_found[s] && !used[s]) ? SID : free_idx[s];
            wire eligible0 = used[s] && ((ORDERED != 0) || ready[s]);
            wire win0 = eligible0 && (!found0[s] || (age[s] < age[pick0[s]]));
            assign found0[s+1] = found0[s] || eligible0;
            assign pick0[s+1] = win0 ? SID : pick0[s];
            wire eligible1 = eligible0 && (pick0[SLOTS] != SID);
            wire win1 = eligible1 && (!found1[s] || (age[s] < age[pick1[s]]));
            assign found1[s+1] = found1[s] || eligible1;
            assign pick1[s+1] = win1 ? SID : pick1[s];
            always @(posedge i_clk) begin
                if (i_rst) begin
                    used[s] <= 1'b0;
                    tags[s] <= 3'd0;
                end else if (squash[tags[s]]) begin
                    used[s] <= 1'b0;
                end else if (allocate) begin
                    used[s] <= 1'b1;
                    tags[s] <= tail;
                end else if (release_entry) used[s] <= 1'b0;
            end
            for (p=0; p<5; p=p+1) begin : operand
                reg busy;
                reg [2:0] q;
                reg [31:0] value;
                wire hit = busy && cdb_valid && (q == cdb_tag);
                // Registered producer results make this forwarding path acyclic.
                // A matching broadcast satisfies the operand for dispatch now.
                assign waiting[p] = busy && !hit;
                assign values[s][32*p +: 32] = hit ? cdb_value : value;
                always @(posedge i_clk) begin
                    if (i_rst) begin
                        busy <= 1'b0;
                        q <= 3'd0;
                        value <= 32'd0;
                    end else if (allocate) begin
                        busy <= issue_wait[p];
                        q <= issue_q[3*p +: 3];
                        value <= issue_values[32*p +: 32];
                    end else if (used[s] && hit) begin
                        busy <= 1'b0;
                        value <= cdb_value;
                    end
                end
            end
        end
    end endgenerate
    wire fq_base_ready, fq_valid, fq_ready0, fq_ready1, fq_take0, fq_take1;
    wire [2:0] fq_tag0, fq_tag1;
    wire [159:0] fq_v0, fq_v1;
    // Floating-point reservation stations: operand storage, CDB wakeup, and age selection.
    generate if (1) begin : fq
        localparam SLOTS = 4;
        localparam ORDERED = 0;
        reg [SLOTS-1:0] used;
        reg [2:0] tags [0:SLOTS-1];
        wire [SLOTS-1:0] ready, base_wait;
        wire [159:0] values [0:SLOTS-1];
        wire [2:0] age [0:SLOTS-1];
        wire [SLOTS:0] free_found, found0, found1;
        wire [2:0] free_idx [0:SLOTS];
        wire [2:0] pick0 [0:SLOTS];
        wire [2:0] pick1 [0:SLOTS];
        assign free_found[0] = 1'b0;
        assign free_idx[0] = 3'd0;
        assign found0[0] = 1'b0;
        assign found1[0] = 1'b0;
        assign pick0[0] = 3'd0;
        assign pick1[0] = 3'd0;
        assign fp_full = &used;
        assign fq_valid = found0[SLOTS];
        assign fq_base_ready = found0[SLOTS] && !base_wait[pick0[SLOTS]];
        assign fq_ready0 = found0[SLOTS] && ready[pick0[SLOTS]];
        assign fq_ready1 = found1[SLOTS] && ready[pick1[SLOTS]];
        assign fq_tag0 = tags[pick0[SLOTS]];
        assign fq_tag1 = tags[pick1[SLOTS]];
        assign fq_v0 = values[pick0[SLOTS]];
        assign fq_v1 = values[pick1[SLOTS]];
        genvar s, p;
        for (s=0; s<SLOTS; s=s+1) begin : slot
            localparam [2:0] SID = s;
            wire allocate = (issue && d_fp) && !fp_full && (free_idx[SLOTS] == SID);
            wire release_entry = (fq_take0 && found0[SLOTS] && (pick0[SLOTS] == SID)) ||
                                 (fq_take1 && found1[SLOTS] && (pick1[SLOTS] == SID));
            wire [4:0] waiting;
            assign ready[s] = !(|waiting);
            assign base_wait[s] = waiting[0];
            assign age[s] = tags[s] - head;
            assign free_found[s+1] = free_found[s] || !used[s];
            assign free_idx[s+1] = (!free_found[s] && !used[s]) ? SID : free_idx[s];
            wire eligible0 = used[s] && ((ORDERED != 0) || ready[s]);
            wire win0 = eligible0 && (!found0[s] || (age[s] < age[pick0[s]]));
            assign found0[s+1] = found0[s] || eligible0;
            assign pick0[s+1] = win0 ? SID : pick0[s];
            wire eligible1 = eligible0 && (pick0[SLOTS] != SID);
            wire win1 = eligible1 && (!found1[s] || (age[s] < age[pick1[s]]));
            assign found1[s+1] = found1[s] || eligible1;
            assign pick1[s+1] = win1 ? SID : pick1[s];
            always @(posedge i_clk) begin
                if (i_rst) begin
                    used[s] <= 1'b0;
                    tags[s] <= 3'd0;
                end else if (squash[tags[s]]) begin
                    used[s] <= 1'b0;
                end else if (allocate) begin
                    used[s] <= 1'b1;
                    tags[s] <= tail;
                end else if (release_entry) used[s] <= 1'b0;
            end
            for (p=0; p<5; p=p+1) begin : operand
                reg busy;
                reg [2:0] q;
                reg [31:0] value;
                wire hit = busy && cdb_valid && (q == cdb_tag);
                // Registered producer results make this forwarding path acyclic.
                // A matching broadcast satisfies the operand for dispatch now.
                assign waiting[p] = busy && !hit;
                assign values[s][32*p +: 32] = hit ? cdb_value : value;
                always @(posedge i_clk) begin
                    if (i_rst) begin
                        busy <= 1'b0;
                        q <= 3'd0;
                        value <= 32'd0;
                    end else if (allocate) begin
                        busy <= issue_wait[p];
                        q <= issue_q[3*p +: 3];
                        value <= issue_values[32*p +: 32];
                    end else if (used[s] && hit) begin
                        busy <= 1'b0;
                        value <= cdb_value;
                    end
                end
            end
        end
    end endgenerate
    wire lq_base_ready, lq_valid, lq_ready0, lq_ready1, lq_take0, lq_take1;
    wire [2:0] lq_tag0, lq_tag1;
    wire [159:0] lq_v0, lq_v1;
    // In-order load/store queue: operand storage, CDB wakeup, and age selection.
    generate if (1) begin : lq
        localparam SLOTS = 8;
        localparam ORDERED = 1;
        reg [SLOTS-1:0] used;
        reg [2:0] tags [0:SLOTS-1];
        wire [SLOTS-1:0] ready, base_wait;
        wire [159:0] values [0:SLOTS-1];
        wire [2:0] age [0:SLOTS-1];
        wire [SLOTS:0] free_found, found0, found1;
        wire [2:0] free_idx [0:SLOTS];
        wire [2:0] pick0 [0:SLOTS];
        wire [2:0] pick1 [0:SLOTS];
        assign free_found[0] = 1'b0;
        assign free_idx[0] = 3'd0;
        assign found0[0] = 1'b0;
        assign found1[0] = 1'b0;
        assign pick0[0] = 3'd0;
        assign pick1[0] = 3'd0;
        assign ls_full = &used;
        assign lq_valid = found0[SLOTS];
        assign lq_base_ready = found0[SLOTS] && !base_wait[pick0[SLOTS]];
        assign lq_ready0 = found0[SLOTS] && ready[pick0[SLOTS]];
        assign lq_ready1 = found1[SLOTS] && ready[pick1[SLOTS]];
        assign lq_tag0 = tags[pick0[SLOTS]];
        assign lq_tag1 = tags[pick1[SLOTS]];
        assign lq_v0 = values[pick0[SLOTS]];
        assign lq_v1 = values[pick1[SLOTS]];
        genvar s, p;
        for (s=0; s<SLOTS; s=s+1) begin : slot
            localparam [2:0] SID = s;
            wire allocate = (issue && d_mem) && !ls_full && (free_idx[SLOTS] == SID);
            wire release_entry = (lq_take0 && found0[SLOTS] && (pick0[SLOTS] == SID)) ||
                                 (lq_take1 && found1[SLOTS] && (pick1[SLOTS] == SID));
            wire [4:0] waiting;
            assign ready[s] = !(|waiting);
            assign base_wait[s] = waiting[0];
            assign age[s] = tags[s] - head;
            assign free_found[s+1] = free_found[s] || !used[s];
            assign free_idx[s+1] = (!free_found[s] && !used[s]) ? SID : free_idx[s];
            wire eligible0 = used[s] && ((ORDERED != 0) || ready[s]);
            wire win0 = eligible0 && (!found0[s] || (age[s] < age[pick0[s]]));
            assign found0[s+1] = found0[s] || eligible0;
            assign pick0[s+1] = win0 ? SID : pick0[s];
            wire eligible1 = eligible0 && (pick0[SLOTS] != SID);
            wire win1 = eligible1 && (!found1[s] || (age[s] < age[pick1[s]]));
            assign found1[s+1] = found1[s] || eligible1;
            assign pick1[s+1] = win1 ? SID : pick1[s];
            always @(posedge i_clk) begin
                if (i_rst) begin
                    used[s] <= 1'b0;
                    tags[s] <= 3'd0;
                end else if (squash[tags[s]]) begin
                    used[s] <= 1'b0;
                end else if (allocate) begin
                    used[s] <= 1'b1;
                    tags[s] <= tail;
                end else if (release_entry) used[s] <= 1'b0;
            end
            for (p=0; p<5; p=p+1) begin : operand
                reg busy;
                reg [2:0] q;
                reg [31:0] value;
                wire hit = busy && cdb_valid && (q == cdb_tag);
                assign waiting[p] = busy;
                assign values[s][32*p +: 32] = value;
                always @(posedge i_clk) begin
                    if (i_rst) begin
                        busy <= 1'b0;
                        q <= 3'd0;
                        value <= 32'd0;
                    end else if (allocate) begin
                        busy <= issue_wait[p];
                        q <= issue_q[3*p +: 3];
                        value <= issue_values[32*p +: 32];
                    end else if (used[s] && hit) begin
                        busy <= 1'b0;
                        value <= cdb_value;
                    end
                end
            end
        end
    end endgenerate

    // One registered INT result, with grant/replace throughput of one/cycle.
    reg int_pending;
    reg [2:0] int_tag;
    reg [31:0] int_value;
    reg int_trap;
    wire int_grant, fp_grant, ld_grant;
    wire [12:0] ex_ctrl = ctrl[iq_tag0];
    wire [31:0] ex_a = ex_ctrl[0] ? pcs[iq_tag0] : iq_v0[31:0];
    wire [31:0] ex_b = ex_ctrl[1] ? imm_value[iq_tag0] : iq_v0[63:32];
    wire [31:0] alu_result;
    wire alu_eq, alu_slt, alu_busy;
    alu integer_alu (
        .i_clk(i_clk), .i_rst(i_rst), .i_opsel(ex_ctrl[4:2]),
        .i_sub(ex_ctrl[5]), .i_unsigned(ex_ctrl[6]), .i_arith(ex_ctrl[7]),
        .i_mext(ex_ctrl[8] && iq_ready0), .i_advance(iq_take0),
        .i_op1(ex_a), .i_op2(ex_b), .o_result(alu_result),
        .o_eq(alu_eq), .o_slt(alu_slt), .o_busy(alu_busy)
    );
    assign iq_take0 = iq_ready0 && (!int_pending || int_grant) && !alu_busy && !i_rst;
    assign iq_take1 = 1'b0;
    wire [31:0] ex_inst = inst[iq_tag0];
    wire ex_branch = ex_ctrl[9];
    wire ex_jump = ex_ctrl[10];
    wire branch_cond = (ex_inst[14] ? alu_slt : alu_eq) ^ ex_inst[12];
    wire branch_taken = ex_jump || (ex_branch && branch_cond);
    wire [31:0] branch_target = ex_ctrl[11] ? {alu_result[31:1],1'b0} :
                                             pcs[iq_tag0] + imm_value[iq_tag0];
    wire target_trap = branch_taken && (branch_target[1:0] != 2'b00);
    wire [31:0] resolved_pc = (branch_taken && !target_trap) ? branch_target : pcs[iq_tag0]+32'd4;
    assign control_resolve = iq_take0 && (ex_branch || ex_jump);
    assign branch_age = iq_tag0 - head;
    assign redirect = control_resolve &&
        ((predicted_next[iq_tag0] != resolved_pc) || target_trap);
    assign redirect_pc = resolved_pc;
    wire [31:0] csr_old = (ex_inst[31:20] == 12'h001) ? {27'd0,fcsr[4:0]} :
                         (ex_inst[31:20] == 12'h002) ? {29'd0,fcsr[7:5]} : {24'd0,fcsr};
    wire [31:0] ex_value = is_csr[iq_tag0] ? csr_old :
        ex_branch ? 32'd0 : ex_jump ? pcs[iq_tag0]+32'd4 :
        ex_ctrl[12] ? imm_value[iq_tag0] : alu_result;
    always @(posedge i_clk) begin
        if (i_rst) begin
            int_pending <= 1'b0; int_tag <= 3'd0; int_value <= 32'd0; int_trap <= 1'b0;
        end else if (iq_take0) begin
            int_pending <= 1'b1; int_tag <= iq_tag0;
            int_value <= ex_value; int_trap <= target_trap;
        end else if (int_grant) int_pending <= 1'b0;
    end

    // Two Phase 6 FPUs. Their private CSR state stays at reset; this hart
    // resolves dynamic rounding and commits flags/CSR changes in ROB order.
    reg [1:0] fp_pending;
    reg [2:0] fp_tag [0:1];
    reg [31:0] fp_value [0:1];
    reg [4:0] fp_flags [0:1];
    reg [1:0] fp_trap;
    wire [2:0] fp_age0 = fp_tag[0]-head;
    wire [2:0] fp_age1 = fp_tag[1]-head;
    wire fp_select1 = fp_pending[1] && (!fp_pending[0] || (fp_age1 < fp_age0));
    wire [1:0] fp_ack = {fp_grant && fp_select1, fp_grant && !fp_select1};
    wire [1:0] fp_free = ~fp_pending | fp_ack;
    wire [1:0] fp_take;
    assign fp_take[0] = fp_free[0] && fq_ready0 && !i_rst && !redirect;
    assign fp_take[1] = fp_free[1] && (fp_free[0] ? fq_ready1 : fq_ready0) && !i_rst && !redirect;
    assign fq_take0 = fp_take[0] || fp_take[1];
    assign fq_take1 = fp_take[0] && fp_take[1];
    wire [2:0] fp_dispatch_tag [0:1];
    wire [159:0] fp_dispatch_values [0:1];
    assign fp_dispatch_tag[0] = fq_tag0;
    assign fp_dispatch_tag[1] = fp_free[0] ? fq_tag1 : fq_tag0;
    assign fp_dispatch_values[0] = fq_v0;
    assign fp_dispatch_values[1] = fp_free[0] ? fq_v1 : fq_v0;
    genvar fu;
    generate for (fu=0; fu<2; fu=fu+1) begin : floating_unit
        wire [31:0] original_inst = inst[fp_dispatch_tag[fu]];
        wire needs_rm = (original_inst[6:0] != 7'h53) ||
            (original_inst[31:25] == 7'h00) || (original_inst[31:25] == 7'h04) ||
            (original_inst[31:25] == 7'h08) || (original_inst[31:25] == 7'h0c) ||
            (original_inst[31:25] == 7'h2c) || (original_inst[31:25] == 7'h60) ||
            (original_inst[31:25] == 7'h68);
        wire dynamic_rm = needs_rm && (original_inst[14:12] == 3'b111);
        wire rm_trap = dynamic_rm && (fcsr[7:5] > 3'd4);
        wire [31:0] fp_inst = dynamic_rm ?
            {original_inst[31:15],fcsr[7:5],original_inst[11:0]} : original_inst;
        wire [31:0] fp_bits, int_bits;
        wire [4:0] operation_flags;
        fpu execution (
            .i_clk(i_clk), .i_rst(i_rst), .i_inst(fp_inst),
            .i_valid(fp_take[fu]), .i_advance(1'b0),
            .i_frs1(fp_dispatch_values[fu][95:64]),
            .i_frs2(fp_dispatch_values[fu][127:96]),
            .i_frs3(fp_dispatch_values[fu][159:128]),
            .i_xrs1(fp_dispatch_values[fu][31:0]),
            .o_fp_result(fp_bits), .o_int_result(int_bits),
            .o_fflags(operation_flags), .o_busy(), .o_rm_trap()
        );
        always @(posedge i_clk) begin
            if (i_rst) begin
                fp_pending[fu] <= 1'b0; fp_tag[fu] <= 3'd0;
                fp_value[fu] <= 32'd0; fp_flags[fu] <= 5'd0; fp_trap[fu] <= 1'b0;
            end else if (squash[fp_tag[fu]]) begin
                fp_pending[fu] <= 1'b0;
            end else if (fp_take[fu]) begin
                fp_pending[fu] <= 1'b1;
                fp_tag[fu] <= fp_dispatch_tag[fu];
                fp_value[fu] <= fp_write[fp_dispatch_tag[fu]] ? fp_bits : int_bits;
                fp_flags[fu] <= rm_trap ? 5'd0 : operation_flags;
                fp_trap[fu] <= rm_trap;
            end else if (fp_ack[fu]) fp_pending[fu] <= 1'b0;
        end
    end endgenerate


    // LSU: only its oldest entry may address the Phase 5 data cache.
    // Cache requests are word/mask based, so align and shift at this boundary.
    wire [31:0] ls_inst = inst[lq_tag0];
    wire [31:0] ls_address = lq_v0[31:0] + imm_value[lq_tag0];
    wire [1:0] ls_offset = ls_address[1:0];
    wire ls_byte = ls_inst[13:12] == 2'b00;
    wire ls_half = ls_inst[13:12] == 2'b01;
    wire [1:0] ls_align = ls_byte ? 2'b00 : ls_half ? 2'b01 : 2'b11;
    wire ls_misaligned = (ls_offset & ls_align) != 2'b00;
    wire [31:0] ls_store = (ls_inst[6:0] == 7'h27) ? lq_v0[127:96] : lq_v0[63:32];
    wire [3:0] byte_mask = (ls_offset == 2'd0) ? 4'b0001 :
        (ls_offset == 2'd1) ? 4'b0010 : (ls_offset == 2'd2) ? 4'b0100 : 4'b1000;
    wire [3:0] ls_mask = ls_byte ? byte_mask : ls_half ?
        (ls_offset[1] ? 4'b1100 : 4'b0011) : 4'b1111;
    wire [31:0] ls_shifted_store = (ls_offset == 2'd0) ? ls_store :
        (ls_offset == 2'd1) ? {ls_store[23:0],8'd0} :
        (ls_offset == 2'd2) ? {ls_store[15:0],16'd0} : {ls_store[7:0],24'd0};
    wire dc_ready;
    wire [31:0] dc_data;
    reg load_buffered;
    reg [31:0] load_value;
    wire ls_access = lq_ready0 && !ls_misaligned && !i_rst;
    wire store_request = ls_access && is_store[lq_tag0] && (count != 4'd0) &&
                         (head == lq_tag0) && done[head] && !trapped[head];
    wire load_request = ls_access && is_load[lq_tag0] && !load_buffered;
    wire ls_trap_event = lq_ready0 && ls_misaligned && !i_rst;
    wire [31:0] shifted_load = (ls_offset == 2'd0) ? dc_data :
        (ls_offset == 2'd1) ? {8'd0,dc_data[31:8]} :
        (ls_offset == 2'd2) ? {16'd0,dc_data[31:16]} : {24'd0,dc_data[31:24]};
    wire [31:0] extended_load = ls_byte ?
        {{24{!ls_inst[14] && shifted_load[7]}},shifted_load[7:0]} : ls_half ?
        {{16{!ls_inst[14] && shifted_load[15]}},shifted_load[15:0]} : shifted_load;
    wire ld_valid = !i_rst && (load_buffered || (load_request && dc_ready));
    wire [31:0] ld_value = load_buffered ? load_value : extended_load;
    assign lq_take0 = ld_grant || ls_trap_event || (commit && is_store[head] && !trapped[head]);
    assign lq_take1 = 1'b0;
    always @(posedge i_clk) begin
        if (i_rst) begin load_buffered <= 1'b0; load_value <= 32'd0; end
        else if (ld_grant) load_buffered <= 1'b0;
        else if (load_request && dc_ready) begin
            load_buffered <= 1'b1; load_value <= extended_load;
        end
    end
    cache #(.EVICT_POLICY(EVICT_POLICY), .NUM_WAYS(NUM_WAYS),
        .CACHE_SIZE(CACHE_SIZE), .BLOCK_SIZE(BLOCK_SIZE), .PREFETCH_EN(PREFETCH_EN)) dcache (
        .i_clk(i_clk), .i_rst(i_rst), .i_ren(load_request), .i_wen(store_request),
        .i_addr({ls_address[31:2],2'b00}), .i_mask(ls_mask), .i_wdata(ls_shifted_store),
        .i_flush(1'b0), .o_ready(dc_ready), .o_rdata(dc_data),
        .o_mem_rd(o_mem_rd), .o_mem_rd_addr(o_mem_rd_addr),
        .i_mem_valid(i_mem_valid), .i_mem_rd_data(i_mem_rd_data),
        .o_mem_wr(o_mem_wr), .o_mem_wr_addr(o_mem_wr_addr),
        .o_mem_wr_data(o_mem_wr_data), .o_mem_wr_be(o_mem_wr_be)
    );
    cdb_arb #(.TAG_W(3)) common_bus (
        .i_rob_head(head), .i_int_v(int_pending && !i_rst), .i_int_tag(int_tag), .i_int_value(int_value),
        .i_fp_v((|fp_pending) && !i_rst), .i_fp_tag(fp_tag[fp_select1]), .i_fp_value(fp_value[fp_select1]),
        .i_ld_v(ld_valid), .i_ld_tag(lq_tag0), .i_ld_value(ld_value),
        .o_int_grant(int_grant), .o_fp_grant(fp_grant), .o_ld_grant(ld_grant),
        .o_cdb_valid(cdb_valid), .o_cdb_tag(cdb_tag), .o_cdb_value(cdb_value)
    );
    assign cdb_trap = (int_grant && int_trap) || (fp_grant && fp_trap[fp_select1]);
    assign cdb_flags = fp_grant ? fp_flags[fp_select1] : 5'd0;
    assign o_complete_valid = cdb_valid;
    assign o_complete_tag = cdb_tag;
    assign o_complete_rd = cdb_trap ? 5'd0 : fp_write[cdb_tag] ? frd[cdb_tag] : rd[cdb_tag];
    assign o_complete_value = cdb_value;
    assign o_complete_pc = pcs[cdb_tag];

    // Only unresolved alignment bars younger issue. A known-aligned access
    // lets younger instructions issue even while store data or cache is pending.
    // On a fault, hold through retirement so its discarded rename cannot leak
    // a value or leave dependent consumers asleep forever.
    wire [31:0] issue_address = issue_values[31:0] + d_imm;
    wire issue_alignment_unknown = issue_wait[0] ||
        ((issue_address[1:0] & d_dmem_align) != 2'b00);
    reg [2:0] mem_guard_tag;
    always @(posedge i_clk) begin
        if (i_rst) begin
            mem_guard <= 1'b0; mem_guard_tag <= 3'd0;
        end else if (issue && d_mem) begin
            mem_guard <= issue_alignment_unknown; mem_guard_tag <= tail;
        end else if ((lq_base_ready && (lq_tag0 == mem_guard_tag) && !ls_misaligned) ||
                     (commit && (head == mem_guard_tag))) mem_guard <= 1'b0;
    end

    assign commit = (count != 4'd0) && done[head] && !i_rst &&
        (!is_store[head] || trapped[head] || (store_request && dc_ready));
    wire [31:0] retiring_inst = inst[head];
    wire [31:0] csr_source = retiring_inst[14] ? {27'd0,retiring_inst[19:15]} : operands[head][31:0];
    wire [31:0] csr_before = result[head];
    wire [31:0] csr_after = (retiring_inst[13:12] == 2'b01) ? csr_source :
        (retiring_inst[13:12] == 2'b10) ? (csr_before | csr_source) : (csr_before & ~csr_source);
    wire csr_write = is_csr[head] && ((retiring_inst[13:12] == 2'b01) || (retiring_inst[19:15] != 5'd0));
    wire [7:0] committed_fcsr = csr_write ?
        ((retiring_inst[31:20] == 12'h001) ? {fcsr[7:5],csr_after[4:0]} :
         (retiring_inst[31:20] == 12'h002) ? {csr_after[2:0],fcsr[4:0]} : csr_after[7:0]) :
        {fcsr[7:5],(fcsr[4:0] | flags[head])};
    always @(posedge i_clk) begin
        if (i_rst) begin
            head <= 3'd0; tail <= 3'd0; count <= 4'd0;
            recovering <= 1'b0;
            ctrl_inflight <= 1'b0; csr_inflight <= 1'b0; halt_lock <= 1'b0; fcsr <= 8'd0;
        end else begin
            if (redirect) begin
                // Discard the younger suffix. Preserve older instructions and
                // the resolving branch, including a simultaneous older commit.
                count <= {1'b0,branch_age} + 4'd1 - {3'd0,commit};
                tail <= iq_tag0 + 3'd1;
                recovering <= 1'b1;
            end else begin
                count <= count + {3'd0,issue} - {3'd0,commit};
                if (issue) tail <= tail + 3'd1;
                if (recovery_done) recovering <= 1'b0;
            end
            if (commit) begin
                head <= head + 3'd1;
                if (!trapped[head]) fcsr <= committed_fcsr;
                if (is_csr[head]) csr_inflight <= 1'b0;

            end
            if (control_resolve) ctrl_inflight <= 1'b0;
            if (issue && (d_branch || d_jump)) ctrl_inflight <= 1'b1;
            if (issue && d_csr) csr_inflight <= 1'b1;
            if (issue && d_halt) halt_lock <= 1'b1;
        end
    end
    // Recovery intentionally drains the surviving prefix before clearing both
    // RATs. Architectural RF values are then authoritative, including older
    // commits that happened while a younger speculative rename hid them.
    // This avoids restoring a stale rename checkpoint. No new issue is allowed
    // during recovery, and no younger memory/CSR request was launched.
    genvar bp;
    generate for (bp=0; bp<64; bp=bp+1) begin : predictor_entry
        localparam [5:0] INDEX = bp;
        always @(posedge i_clk) begin
            if (i_rst) begin
                bht[bp] <= 2'b01;
                local_history[bp] <= 2'b00;
                btb_valid[bp] <= 1'b0;
                btb_tag[bp] <= 24'd0;
                btb_target[bp] <= 32'd0;
            end else if (control_resolve && (pcs[iq_tag0][7:2] == INDEX)) begin
                btb_valid[bp] <= !target_trap;
                btb_tag[bp] <= pcs[iq_tag0][31:8];
                btb_target[bp] <= branch_target;
                if (ex_branch) begin
                    local_history[bp] <= {local_history[bp][0],branch_taken};
                    bht[bp] <= branch_taken ?
                        ((bht[bp] == 2'b11) ? 2'b11 : bht[bp]+2'b01) :
                        ((bht[bp] == 2'b00) ? 2'b00 : bht[bp]-2'b01);
                end
            end
        end
    end endgenerate
    genvar pattern;
    generate for (pattern=0; pattern<256; pattern=pattern+1) begin : history_pattern
        localparam [7:0] INDEX = pattern;
        always @(posedge i_clk) begin
            if (i_rst) begin
                pattern_valid[pattern] <= 1'b0;
                pattern_counter[pattern] <= 2'b01;
            end else if (control_resolve && ex_branch && (prediction_index[iq_tag0] == INDEX)) begin
                pattern_valid[pattern] <= 1'b1;
                pattern_counter[pattern] <= !pattern_valid[pattern] ?
                    (branch_taken ? 2'b10 : 2'b01) :
                    branch_taken ? ((pattern_counter[pattern] == 2'b11) ? 2'b11 : pattern_counter[pattern]+2'b01) :
                    ((pattern_counter[pattern] == 2'b00) ? 2'b00 : pattern_counter[pattern]-2'b01);
            end
        end
    end endgenerate
    genvar r;
    generate for (r=0; r<8; r=r+1) begin : rob_entry
        localparam [2:0] R = r;
        wire [2:0] entry_age = R - head;
        assign squash[r] = redirect && rob_live[r] && (entry_age > branch_age);
        always @(posedge i_clk) begin
            if (i_rst) rob_live[r] <= 1'b0;
            else if (squash[r]) rob_live[r] <= 1'b0;
            else if (issue && (tail == R)) rob_live[r] <= 1'b1;
            else if (commit && (head == R)) rob_live[r] <= 1'b0;
        end
        always @(posedge i_clk) begin
            if (i_rst) begin
                done[r] <= 1'b0; trapped[r] <= 1'b0; predicted_next[r] <= 32'd0; prediction_index[r] <= 8'd0;
                inst[r] <= 32'd0; pcs[r] <= 32'd0; next_pc[r] <= 32'd0;
                result[r] <= 32'd0; operands[r] <= 160'd0; src_addr[r] <= 25'd0;
                rd[r] <= 5'd0; frd[r] <= 5'd0; flags[r] <= 5'd0;
                fp_write[r] <= 1'b0; is_store[r] <= 1'b0; is_load[r] <= 1'b0;
                is_halt[r] <= 1'b0; is_csr[r] <= 1'b0;
                imm_value[r] <= 32'd0; ctrl[r] <= 13'd0;
                mem_addr[r] <= 32'd0; mem_wdata[r] <= 32'd0; mem_rdata[r] <= 32'd0; mem_mask[r] <= 4'd0;
            end else if (squash[r]) begin
                done[r] <= 1'b0; trapped[r] <= 1'b0;
            end else if (issue && (tail == R)) begin
                done[r] <= !d_legal || d_halt || issue_rm_trap;
                trapped[r] <= !d_legal || issue_rm_trap;
                predicted_next[r] <= ifid_predicted_next;
                prediction_index[r] <= ifid_prediction_index;
                inst[r] <= ifid_inst; pcs[r] <= ifid_pc; next_pc[r] <= ifid_pc+32'd4;
                result[r] <= 32'd0; operands[r] <= issue_values;
                src_addr[r] <= {id_frs3,id_frs2,id_frs1,id_rs2,id_rs1};
                rd[r] <= issue_rm_trap ? 5'd0 : d_rd; frd[r] <= ifid_inst[11:7];
                flags[r] <= 5'd0; fp_write[r] <= d_frd_en && !issue_rm_trap;
                is_store[r] <= d_dmem_wen; is_load[r] <= d_dmem_ren;
                is_halt[r] <= d_halt; is_csr[r] <= d_csr;
                imm_value[r] <= d_imm;
                ctrl[r] <= {d_rd_sel[1],d_pc_sel,d_jump,d_branch,d_mext,d_alu_arith,
                            d_alu_unsigned,d_alu_sub,d_alu_opsel,d_op2_sel,d_op1_sel};
                mem_addr[r] <= 32'd0; mem_wdata[r] <= 32'd0; mem_rdata[r] <= 32'd0; mem_mask[r] <= 4'd0;
            end else begin
                if (cdb_valid && (cdb_tag == R)) begin
                    done[r] <= 1'b1; result[r] <= cdb_value;
                    trapped[r] <= cdb_trap; flags[r] <= cdb_flags;
                end
                if (iq_take0 && (iq_tag0 == R)) begin
                    operands[r] <= iq_v0;
                    next_pc[r] <= resolved_pc;
                end
                if (fp_take[0] && (fp_dispatch_tag[0] == R)) operands[r] <= fp_dispatch_values[0];
                if (fp_take[1] && (fp_dispatch_tag[1] == R)) operands[r] <= fp_dispatch_values[1];
                if (lq_ready0 && (lq_tag0 == R)) begin
                    operands[r] <= lq_v0;
                    mem_addr[r] <= ls_address; mem_mask[r] <= ls_mask; mem_wdata[r] <= ls_shifted_store;
                    if (is_store[r] || ls_misaligned) done[r] <= 1'b1;
                    if (ls_misaligned) trapped[r] <= 1'b1;
                    if (load_request && dc_ready) mem_rdata[r] <= dc_data;
                end
            end
        end
    end endgenerate
    assign o_retire_valid = commit;
    assign o_retire_inst = inst[head];
    assign o_retire_pc = pcs[head];
    assign o_retire_next_pc = next_pc[head];
    assign o_retire_trap = trapped[head];
    assign o_retire_halt = is_halt[head];
    assign o_retire_rs1_raddr = src_addr[head][4:0];
    assign o_retire_rs2_raddr = src_addr[head][9:5];
    assign o_retire_rs1_rdata = operands[head][31:0];
    assign o_retire_rs2_rdata = operands[head][63:32];
    assign o_retire_rd_waddr = trapped[head] ? 5'd0 : rd[head];
    assign o_retire_rd_wdata = result[head];
    assign o_retire_frs1_raddr = src_addr[head][14:10];
    assign o_retire_frs2_raddr = src_addr[head][19:15];
    assign o_retire_frs3_raddr = src_addr[head][24:20];
    assign o_retire_frs1_rdata = operands[head][95:64];
    assign o_retire_frs2_rdata = operands[head][127:96];
    assign o_retire_frs3_rdata = operands[head][159:128];
    assign o_retire_frd_wen = fp_write[head] && !trapped[head];
    assign o_retire_frd_waddr = frd[head];
    assign o_retire_frd_wdata = result[head];
    assign o_retire_fflags = trapped[head] ? fcsr[4:0] : committed_fcsr[4:0];
    assign o_retire_dmem_addr = {mem_addr[head][31:2], 2'b00};
    assign o_retire_dmem_mask = (trapped[head] || (!is_load[head] && !is_store[head])) ? 4'd0 : mem_mask[head];
    assign o_retire_dmem_ren = is_load[head] && !trapped[head];
    assign o_retire_dmem_wen = is_store[head] && !trapped[head];
    assign o_retire_dmem_rdata = mem_rdata[head];
    assign o_retire_dmem_wdata = mem_wdata[head];
endmodule
`default_nettype wire
