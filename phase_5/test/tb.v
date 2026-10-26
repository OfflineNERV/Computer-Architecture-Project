`timescale 1ns/1ps
module tb;
    parameter EVICT_POLICY = 0;
    parameter NUM_WAYS     = 128;
    parameter CACHE_SIZE   = 16;
    parameter BLOCK_SIZE   = 128;
    parameter PREFETCH_EN  = 0;
    parameter LAT          = 4;
    parameter FWD_EN       = 1;
    parameter BYPASS_EN    = 1;
    localparam LW = BLOCK_SIZE*8;
    localparam WPB = BLOCK_SIZE/4;

    reg clk = 0, rst = 1;
    always #5 clk = ~clk;

    reg [31:0] imem [0:16383];
    reg [31:0] dmem [0:16383];
    reg [31:0] gold [0:16383];

    wire im_rd; wire [31:0] im_addr; reg im_valid; reg [LW-1:0] im_data;
    wire dm_rd; wire [31:0] dm_raddr; reg dm_valid; reg [LW-1:0] dm_data;
    wire dm_wr; wire [31:0] dm_waddr; wire [LW-1:0] dm_wdata; wire [BLOCK_SIZE-1:0] dm_be;

    wire rv, rhalt, rtrap; wire [31:0] rinst, rpc;

    hart #(.RESET_ADDR(32'h00400000), .FWD_EN(FWD_EN), .BYPASS_EN(BYPASS_EN),
           .EVICT_POLICY(EVICT_POLICY), .NUM_WAYS(NUM_WAYS), .CACHE_SIZE(CACHE_SIZE),
           .BLOCK_SIZE(BLOCK_SIZE), .PREFETCH_EN(PREFETCH_EN)) dut (
        .i_clk(clk), .i_rst(rst),
        .o_imem_rd(im_rd), .o_imem_rd_addr(im_addr), .i_imem_valid(im_valid), .i_imem_rd_data(im_data),
        .o_dmem_rd(dm_rd), .o_dmem_rd_addr(dm_raddr), .i_dmem_valid(dm_valid), .i_dmem_rd_data(dm_data),
        .o_dmem_wr(dm_wr), .o_dmem_wr_addr(dm_waddr), .o_dmem_wr_data(dm_wdata), .o_dmem_wr_be(dm_be),
        .o_retire_valid(rv), .o_retire_inst(rinst), .o_retire_trap(rtrap), .o_retire_halt(rhalt),
        .o_retire_rs1_raddr(), .o_retire_rs2_raddr(), .o_retire_rs1_rdata(), .o_retire_rs2_rdata(),
        .o_retire_rd_waddr(), .o_retire_rd_wdata(), .o_retire_dmem_addr(), .o_retire_dmem_mask(),
        .o_retire_dmem_ren(), .o_retire_dmem_wen(), .o_retire_dmem_rdata(), .o_retire_dmem_wdata(),
        .o_retire_pc(rpc), .o_retire_next_pc());

    // Pipelined read queues: request recorded with due time; reads sample
    // memory when the request is made.
    integer iq_t [0:63]; reg [31:0] iq_a [0:63]; integer iq_h=0, iq_tl=0;
    integer dq_t [0:63]; reg [31:0] dq_a [0:63]; integer dq_h=0, dq_tl=0;
    integer cyc = 0, k, nret = 0, nrd = 0, nwr = 0;

    function [13:0] iw; input [31:0] a; iw = (a - 32'h00400000) >> 2; endfunction
    function [13:0] dw; input [31:0] a; dw = (a - 32'h10010000) >> 2; endfunction

    always @(posedge clk) begin
        cyc <= cyc + 1;
        im_valid <= 0; dm_valid <= 0;
        if (!rst) begin
            if (im_rd) begin iq_t[iq_tl%64] = cyc + LAT; iq_a[iq_tl%64] = im_addr; iq_tl = iq_tl + 1; end
            if (dm_rd) begin dq_t[dq_tl%64] = cyc + LAT; dq_a[dq_tl%64] = dm_raddr; dq_tl = dq_tl + 1; nrd = nrd + 1; end
            if (dm_wr) begin
                nwr = nwr + 1;
                for (k = 0; k < BLOCK_SIZE; k = k + 1)
                    if (dm_be[k]) dmem[dw(dm_waddr) + k/4][(k%4)*8 +: 8] = dm_wdata[k*8 +: 8];
            end
            if (iq_h != iq_tl && iq_t[iq_h%64] <= cyc + 1) begin
                for (k = 0; k < WPB; k = k + 1) im_data[k*32 +: 32] <= imem[iw(iq_a[iq_h%64]) + k];
                im_valid <= 1; iq_h = iq_h + 1;
            end
            if (dq_h != dq_tl && dq_t[dq_h%64] <= cyc + 1) begin
                for (k = 0; k < WPB; k = k + 1) dm_data[k*32 +: 32] <= dmem[dw(dq_a[dq_h%64]) + k];
                dm_valid <= 1; dq_h = dq_h + 1;
            end
            if (rv) begin
                nret = nret + 1;
                if (rhalt) begin
                    k = 0;
                    begin : chk
                        integer j, bad; bad = 0;
                        for (j = 0; j < 16384; j = j + 1)
                            if (dmem[j] !== gold[j]) begin
                                if (bad < 5) $display("MISMATCH word %0d addr %h: got %h exp %h", j, 32'h10010000+j*4, dmem[j], gold[j]);
                                bad = bad + 1;
                            end
                        $display("RESULT %s  ways=%0d size=%0dKB blk=%0d pol=%0d pf=%0d lat=%0d fwd=%0d byp=%0d | retired=%0d cycles=%0d mem_rd=%0d mem_wr=%0d bad=%0d",
                            bad==0 ? "PASS" : "FAIL", NUM_WAYS, CACHE_SIZE, BLOCK_SIZE, EVICT_POLICY, PREFETCH_EN, LAT, FWD_EN, BYPASS_EN, nret, cyc, nrd, nwr, bad);
                    end
                    $finish;
                end
            end
        end
    end

    initial begin
        for (k = 0; k < 16384; k = k + 1) begin imem[k] = 32'h00000013; dmem[k] = 0; end
        $readmemh("random_program.hex", imem);
        $readmemh("random_dmem.hex", gold);
        im_valid = 0; dm_valid = 0;
        repeat (3) @(posedge clk);
        #1 rst = 0;
        #(20000000);
        $display("RESULT TIMEOUT ways=%0d blk=%0d pol=%0d pf=%0d retired=%0d", NUM_WAYS, BLOCK_SIZE, EVICT_POLICY, PREFETCH_EN, nret);
        $finish;
    end
endmodule