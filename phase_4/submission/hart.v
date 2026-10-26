`default_nettype none

module hart #(
    parameter RESET_ADDR = 32'h00400000
) (
    input  wire        i_clk,
    input  wire        i_rst,

    output wire [31:0] o_imem_raddr,
    input  wire [31:0] i_imem_rdata,

    output wire [31:0] o_dmem_addr,
    output wire        o_dmem_ren,
    output wire        o_dmem_wen,
    output wire [31:0] o_dmem_wdata,
    output wire [ 3:0] o_dmem_mask,
    input  wire [31:0] i_dmem_rdata,

    output wire        o_retire_valid,
    output wire [31:0] o_retire_inst,
    output wire        o_retire_trap,
    output wire        o_retire_halt,
    output wire [ 4:0] o_retire_rs1_raddr,
    output wire [31:0] o_retire_rs1_rdata,
    output wire [ 4:0] o_retire_rs2_raddr,
    output wire [31:0] o_retire_rs2_rdata,
    output wire [ 4:0] o_retire_rd_waddr,
    output wire [31:0] o_retire_rd_wdata,
    output wire [31:0] o_retire_pc,
    output wire [31:0] o_retire_next_pc,

    output wire [31:0] o_retire_dmem_addr,
    output wire        o_retire_dmem_ren,
    output wire        o_retire_dmem_wen,
    output wire [ 3:0] o_retire_dmem_mask,
    output wire [31:0] o_retire_dmem_wdata,
    output wire [31:0] o_retire_dmem_rdata
);
    localparam [31:0] NOP = 32'h00000013;

    localparam [6:0] OPC_JALR   = 7'b1100111;
    localparam [6:0] OPC_BRANCH = 7'b1100011;
    localparam [6:0] OPC_LOAD   = 7'b0000011;
    localparam [6:0] OPC_STORE  = 7'b0100011;
    localparam [6:0] OPC_OPIMM  = 7'b0010011;
    localparam [6:0] OPC_OP     = 7'b0110011;

    wire        stall;
    wire        redirect;
    wire [31:0] redirect_target;
    wire        ex_halt;
    wire [31:0] wb_data;
    reg         halt_lock;

    reg  [31:0] pc;
    wire        stop_fetch = ex_halt | halt_lock;

    assign o_imem_raddr = pc;

    always @(posedge i_clk) begin
        if (i_rst)
            pc <= RESET_ADDR;
        else if (redirect)
            pc <= redirect_target;
        else if (stall | stop_fetch)
            pc <= pc;
        else
            pc <= pc + 32'd4;
    end

    always @(posedge i_clk) begin
        if (i_rst)
            halt_lock <= 1'b0;
        else if (ex_halt)
            halt_lock <= 1'b1;
    end

    reg         ifid_valid;
    reg  [31:0] ifid_pc;
    reg  [31:0] ifid_inst;

    always @(posedge i_clk) begin
        if (i_rst) begin
            ifid_valid <= 1'b0;
            ifid_pc    <= 32'b0;
            ifid_inst  <= NOP;
        end else if (redirect | stop_fetch) begin
            ifid_valid <= 1'b0;
            ifid_pc    <= 32'b0;
            ifid_inst  <= NOP;
        end else if (!stall) begin
            ifid_valid <= 1'b1;
            ifid_pc    <= pc;
            ifid_inst  <= i_imem_rdata;
        end
    end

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
        .o_pc_sel          (d_pc_sel)
    );

    wire [6:0] id_opc = ifid_inst[6:0];
    wire id_uses_rs1 = d_legal & (id_opc == OPC_OP     | id_opc == OPC_OPIMM |
                                  id_opc == OPC_LOAD   | id_opc == OPC_STORE |
                                  id_opc == OPC_BRANCH | id_opc == OPC_JALR);
    wire id_uses_rs2 = d_legal & (id_opc == OPC_OP | id_opc == OPC_STORE |
                                  id_opc == OPC_BRANCH);
    wire [4:0] id_rs1 = id_uses_rs1 ? d_rs1 : 5'd0;
    wire [4:0] id_rs2 = id_uses_rs2 ? d_rs2 : 5'd0;

    wire [31:0] rf_rs1_data;
    wire [31:0] rf_rs2_data;
    wire [ 4:0] memwb_rd_w;

    rf #(.BYPASS_EN(1)) rf_inst (
        .i_clk      (i_clk),
        .i_rst      (i_rst),
        .i_rs1_raddr(id_rs1),
        .o_rs1_rdata(rf_rs1_data),
        .i_rs2_raddr(id_rs2),
        .o_rs2_rdata(rf_rs2_data),
        .i_rd_waddr (memwb_rd_w),
        .i_rd_wdata (wb_data)
    );

    reg         idex_valid;
    reg  [31:0] idex_pc;
    reg  [31:0] idex_inst;
    reg  [ 4:0] idex_rs1;
    reg  [ 4:0] idex_rs2;
    reg  [31:0] idex_rs1_data;
    reg  [31:0] idex_rs2_data;
    reg  [31:0] idex_imm;
    reg  [ 4:0] idex_rd;
    reg         idex_legal;
    reg         idex_halt;
    reg         idex_op1_sel;
    reg         idex_op2_sel;
    reg  [ 2:0] idex_alu_opsel;
    reg         idex_alu_sub;
    reg         idex_alu_unsigned;
    reg         idex_alu_arith;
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
    reg  [ 3:0] idex_rd_sel;
    reg         idex_pc_sel;

    wire load_use = idex_valid & idex_ren & (idex_rd != 5'd0) &
                    ( ((id_rs1 != 5'd0) & (id_rs1 == idex_rd)) |
                      ((id_rs2 != 5'd0) & ~d_dmem_wen & (id_rs2 == idex_rd)) );
    assign stall = ifid_valid & load_use;

    wire idex_flush = redirect | ex_halt;

    always @(posedge i_clk) begin
        if (i_rst) begin
            idex_valid         <= 1'b0;
            idex_pc            <= 32'b0;
            idex_inst          <= NOP;
            idex_rs1           <= 5'd0;
            idex_rs2           <= 5'd0;
            idex_rs1_data      <= 32'b0;
            idex_rs2_data      <= 32'b0;
            idex_imm           <= 32'b0;
            idex_rd            <= 5'd0;
            idex_legal         <= 1'b1;
            idex_halt          <= 1'b0;
            idex_op1_sel       <= 1'b0;
            idex_op2_sel       <= 1'b0;
            idex_alu_opsel     <= 3'b000;
            idex_alu_sub       <= 1'b0;
            idex_alu_unsigned  <= 1'b0;
            idex_alu_arith     <= 1'b0;
            idex_branch        <= 1'b0;
            idex_jump          <= 1'b0;
            idex_branch_equal  <= 1'b0;
            idex_branch_invert <= 1'b0;
            idex_ren           <= 1'b0;
            idex_wen           <= 1'b0;
            idex_align         <= 2'b00;
            idex_memb          <= 1'b0;
            idex_memh          <= 1'b0;
            idex_memw          <= 1'b0;
            idex_memu          <= 1'b0;
            idex_rd_sel        <= 4'b0000;
            idex_pc_sel        <= 1'b0;
        end else if (idex_flush | stall) begin
            idex_valid         <= 1'b0;
            idex_pc            <= 32'b0;
            idex_inst          <= NOP;
            idex_rs1           <= 5'd0;
            idex_rs2           <= 5'd0;
            idex_rs1_data      <= 32'b0;
            idex_rs2_data      <= 32'b0;
            idex_imm           <= 32'b0;
            idex_rd            <= 5'd0;
            idex_legal         <= 1'b1;
            idex_halt          <= 1'b0;
            idex_op1_sel       <= 1'b0;
            idex_op2_sel       <= 1'b0;
            idex_alu_opsel     <= 3'b000;
            idex_alu_sub       <= 1'b0;
            idex_alu_unsigned  <= 1'b0;
            idex_alu_arith     <= 1'b0;
            idex_branch        <= 1'b0;
            idex_jump          <= 1'b0;
            idex_branch_equal  <= 1'b0;
            idex_branch_invert <= 1'b0;
            idex_ren           <= 1'b0;
            idex_wen           <= 1'b0;
            idex_align         <= 2'b00;
            idex_memb          <= 1'b0;
            idex_memh          <= 1'b0;
            idex_memw          <= 1'b0;
            idex_memu          <= 1'b0;
            idex_rd_sel        <= 4'b0000;
            idex_pc_sel        <= 1'b0;
        end else begin
            idex_valid         <= ifid_valid;
            idex_pc            <= ifid_pc;
            idex_inst          <= ifid_inst;
            idex_rs1           <= id_rs1;
            idex_rs2           <= id_rs2;
            idex_rs1_data      <= rf_rs1_data;
            idex_rs2_data      <= rf_rs2_data;
            idex_imm           <= d_imm;
            idex_rd            <= d_rd;
            idex_legal         <= d_legal;
            idex_halt          <= d_halt;
            idex_op1_sel       <= d_op1_sel;
            idex_op2_sel       <= d_op2_sel;
            idex_alu_opsel     <= d_alu_opsel;
            idex_alu_sub       <= d_alu_sub;
            idex_alu_unsigned  <= d_alu_unsigned;
            idex_alu_arith     <= d_alu_arith;
            idex_branch        <= d_branch;
            idex_jump          <= d_jump;
            idex_branch_equal  <= d_branch_equal;
            idex_branch_invert <= d_branch_invert;
            idex_ren           <= d_dmem_ren;
            idex_wen           <= d_dmem_wen;
            idex_align         <= d_dmem_align;
            idex_memb          <= d_dmem_memb;
            idex_memh          <= d_dmem_memh;
            idex_memw          <= d_dmem_memw;
            idex_memu          <= d_dmem_memu;
            idex_rd_sel        <= d_rd_sel;
            idex_pc_sel        <= d_pc_sel;
        end
    end

    reg  [ 4:0] exmem_rd;
    reg  [31:0] exmem_wdata;
    reg  [ 4:0] memwb_rd;

    wire fwd1_exmem = (exmem_rd != 5'd0) & (exmem_rd == idex_rs1);
    wire fwd1_memwb = (memwb_rd != 5'd0) & (memwb_rd == idex_rs1);
    wire fwd2_exmem = (exmem_rd != 5'd0) & (exmem_rd == idex_rs2);
    wire fwd2_memwb = (memwb_rd != 5'd0) & (memwb_rd == idex_rs2);

    wire [31:0] ex_rs1 = fwd1_exmem ? exmem_wdata :
                         fwd1_memwb ? wb_data     : idex_rs1_data;
    wire [31:0] ex_rs2 = fwd2_exmem ? exmem_wdata :
                         fwd2_memwb ? wb_data     : idex_rs2_data;

    wire [31:0] ex_op1 = idex_op1_sel ? idex_pc  : ex_rs1;
    wire [31:0] ex_op2 = idex_op2_sel ? idex_imm : ex_rs2;

    wire [31:0] alu_result;
    wire        alu_eq;
    wire        alu_slt;

    alu alu_inst (
        .i_opsel   (idex_alu_opsel),
        .i_sub     (idex_alu_sub),
        .i_unsigned(idex_alu_unsigned),
        .i_arith   (idex_alu_arith),
        .i_op1     (ex_op1),
        .i_op2     (ex_op2),
        .o_result  (alu_result),
        .o_eq      (alu_eq),
        .o_slt     (alu_slt)
    );

    wire        br_raw   = idex_branch_equal ? alu_eq : alu_slt;
    wire        br_cond  = idex_branch_invert ? ~br_raw : br_raw;
    wire        br_taken = idex_branch & br_cond;

    wire [31:0] ex_pc4    = idex_pc + 32'd4;
    wire [31:0] ex_pc_imm = idex_pc + idex_imm;
    wire [31:0] ex_jalr   = {alu_result[31:1], 1'b0};
    wire [31:0] ex_target = idex_pc_sel ? ex_jalr : ex_pc_imm;

    wire        ex_redirect = idex_valid & (br_taken | idex_jump);
    wire [31:0] ex_next_pc  = ex_redirect ? ex_target : ex_pc4;

    assign redirect        = ex_redirect;
    assign redirect_target = ex_target;
    assign ex_halt         = idex_valid & idex_halt;

    wire [1:0] ex_off        = alu_result[1:0];
    wire       ex_mem_active = idex_ren | idex_wen;
    wire       ex_misaligned = ex_mem_active & ((ex_off & idex_align) != 2'b00);
    wire       ex_trap       = ~idex_legal | ex_misaligned;

    wire [3:0] mask_byte = (ex_off == 2'b00) ? 4'b0001 :
                           (ex_off == 2'b01) ? 4'b0010 :
                           (ex_off == 2'b10) ? 4'b0100 : 4'b1000;
    wire [3:0] mask_half = ex_off[1] ? 4'b1100 : 4'b0011;
    wire [3:0] ex_mask   = idex_memb ? mask_byte :
                           idex_memh ? mask_half :
                           idex_memw ? 4'b1111   : 4'b0000;

    wire [31:0] ex_rd_val = idex_rd_sel[2] ? ex_pc4 :
                            idex_rd_sel[1] ? idex_imm : alu_result;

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
    reg  [31:0] exmem_alu;
    reg         exmem_is_load;
    reg         exmem_ren;
    reg         exmem_wen;
    reg  [ 3:0] exmem_mask;
    reg         exmem_memb;
    reg         exmem_memh;
    reg         exmem_memu;

    always @(posedge i_clk) begin
        if (i_rst) begin
            exmem_valid    <= 1'b0;
            exmem_pc       <= 32'b0;
            exmem_inst     <= NOP;
            exmem_next_pc  <= 32'b0;
            exmem_trap     <= 1'b0;
            exmem_halt     <= 1'b0;
            exmem_rs1      <= 5'd0;
            exmem_rs1_data <= 32'b0;
            exmem_rs2      <= 5'd0;
            exmem_rs2_data <= 32'b0;
            exmem_rd       <= 5'd0;
            exmem_wdata    <= 32'b0;
            exmem_alu      <= 32'b0;
            exmem_is_load  <= 1'b0;
            exmem_ren      <= 1'b0;
            exmem_wen      <= 1'b0;
            exmem_mask     <= 4'b0000;
            exmem_memb     <= 1'b0;
            exmem_memh     <= 1'b0;
            exmem_memu     <= 1'b0;
        end else begin
            exmem_valid    <= idex_valid;
            exmem_pc       <= idex_pc;
            exmem_inst     <= idex_inst;
            exmem_next_pc  <= ex_next_pc;
            exmem_trap     <= ex_trap;
            exmem_halt     <= idex_halt;
            exmem_rs1      <= idex_rs1;
            exmem_rs1_data <= ex_rs1;
            exmem_rs2      <= idex_rs2;
            exmem_rs2_data <= ex_rs2;
            exmem_rd       <= ex_trap ? 5'd0 : idex_rd;
            exmem_wdata    <= ex_rd_val;
            exmem_alu      <= alu_result;
            exmem_is_load  <= idex_rd_sel[3];
            exmem_ren      <= idex_ren & ~ex_trap;
            exmem_wen      <= idex_wen & ~ex_trap;
            exmem_mask     <= ex_mask;
            exmem_memb     <= idex_memb;
            exmem_memh     <= idex_memh;
            exmem_memu     <= idex_memu;
        end
    end

    wire        mem_fwd_rs2 = (exmem_rs2 != 5'd0) & (memwb_rd != 5'd0) &
                              (exmem_rs2 == memwb_rd);
    wire [31:0] mem_rs2     = mem_fwd_rs2 ? wb_data : exmem_rs2_data;

    wire [1:0]  mem_off = exmem_alu[1:0];
    wire [31:0] mem_wdata = (mem_off == 2'b00) ? mem_rs2 :
                            (mem_off == 2'b01) ? {mem_rs2[23:0],  8'b0} :
                            (mem_off == 2'b10) ? {mem_rs2[15:0], 16'b0} :
                                                 {mem_rs2[ 7:0], 24'b0};

    wire [31:0] mem_addr = {exmem_alu[31:2], 2'b00};

    assign o_dmem_addr  = mem_addr;
    assign o_dmem_ren   = exmem_ren;
    assign o_dmem_wen   = exmem_wen;
    assign o_dmem_wdata = mem_wdata;
    assign o_dmem_mask  = exmem_mask;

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
    reg  [31:0] memwb_wdata;
    reg         memwb_is_load;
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

    always @(posedge i_clk) begin
        if (i_rst) begin
            memwb_valid      <= 1'b0;
            memwb_pc         <= 32'b0;
            memwb_inst       <= NOP;
            memwb_next_pc    <= 32'b0;
            memwb_trap       <= 1'b0;
            memwb_halt       <= 1'b0;
            memwb_rs1        <= 5'd0;
            memwb_rs1_data   <= 32'b0;
            memwb_rs2        <= 5'd0;
            memwb_rs2_data   <= 32'b0;
            memwb_rd         <= 5'd0;
            memwb_wdata      <= 32'b0;
            memwb_is_load    <= 1'b0;
            memwb_off        <= 2'b00;
            memwb_memb       <= 1'b0;
            memwb_memh       <= 1'b0;
            memwb_memu       <= 1'b0;
            memwb_dmem_addr  <= 32'b0;
            memwb_dmem_ren   <= 1'b0;
            memwb_dmem_wen   <= 1'b0;
            memwb_dmem_mask  <= 4'b0000;
            memwb_dmem_wdata <= 32'b0;
            memwb_dmem_rdata <= 32'b0;
        end else begin
            memwb_valid      <= exmem_valid;
            memwb_pc         <= exmem_pc;
            memwb_inst       <= exmem_inst;
            memwb_next_pc    <= exmem_next_pc;
            memwb_trap       <= exmem_trap;
            memwb_halt       <= exmem_halt;
            memwb_rs1        <= exmem_rs1;
            memwb_rs1_data   <= exmem_rs1_data;
            memwb_rs2        <= exmem_rs2;
            memwb_rs2_data   <= mem_rs2;
            memwb_rd         <= exmem_rd;
            memwb_wdata      <= exmem_wdata;
            memwb_is_load    <= exmem_is_load;
            memwb_off        <= mem_off;
            memwb_memb       <= exmem_memb;
            memwb_memh       <= exmem_memh;
            memwb_memu       <= exmem_memu;
            memwb_dmem_addr  <= mem_addr;
            memwb_dmem_ren   <= exmem_ren;
            memwb_dmem_wen   <= exmem_wen;
            memwb_dmem_mask  <= exmem_mask;
            memwb_dmem_wdata <= mem_wdata;
            memwb_dmem_rdata <= i_dmem_rdata;
        end
    end

    wire [7:0] load_byte = (memwb_off == 2'b00) ? memwb_dmem_rdata[ 7: 0] :
                           (memwb_off == 2'b01) ? memwb_dmem_rdata[15: 8] :
                           (memwb_off == 2'b10) ? memwb_dmem_rdata[23:16] :
                                                  memwb_dmem_rdata[31:24];
    wire [15:0] load_half = memwb_off[1] ? memwb_dmem_rdata[31:16] : memwb_dmem_rdata[15:0];

    wire [31:0] load_byte_ext = memwb_memu ? {24'b0, load_byte}
                                           : {{24{load_byte[7]}}, load_byte};
    wire [31:0] load_half_ext = memwb_memu ? {16'b0, load_half}
                                           : {{16{load_half[15]}}, load_half};

    wire [31:0] load_data = memwb_memb ? load_byte_ext :
                            memwb_memh ? load_half_ext : memwb_dmem_rdata;

    assign wb_data     = memwb_is_load ? load_data : memwb_wdata;
    assign memwb_rd_w  = memwb_rd;

    assign o_retire_valid      = memwb_valid & ~i_rst;
    assign o_retire_inst       = memwb_inst;
    assign o_retire_trap       = memwb_trap;
    assign o_retire_halt       = memwb_halt;
    assign o_retire_rs1_raddr  = memwb_rs1;
    assign o_retire_rs1_rdata  = memwb_rs1_data;
    assign o_retire_rs2_raddr  = memwb_rs2;
    assign o_retire_rs2_rdata  = memwb_rs2_data;
    assign o_retire_rd_waddr   = memwb_rd;
    assign o_retire_rd_wdata   = wb_data;
    assign o_retire_pc         = memwb_pc;
    assign o_retire_next_pc    = memwb_next_pc;

    assign o_retire_dmem_addr  = memwb_dmem_addr;
    assign o_retire_dmem_ren   = memwb_dmem_ren;
    assign o_retire_dmem_wen   = memwb_dmem_wen;
    assign o_retire_dmem_mask  = memwb_dmem_mask;
    assign o_retire_dmem_wdata = memwb_dmem_wdata;
    assign o_retire_dmem_rdata = memwb_dmem_rdata;

endmodule

`default_nettype wire
