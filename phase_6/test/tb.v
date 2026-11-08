`timescale 1ns / 1ps
`default_nettype none

module hart_tb;

    // ============================================================
    // Test configuration
    // ============================================================

    localparam BLOCK_SIZE   = 16;
    localparam CACHE_SIZE   = 2;
    localparam NUM_WAYS     = 4;
    localparam EVICT_POLICY = 1;
    localparam PREFETCH_EN  = 1;

    localparam MEM_DELAY = 4;

    localparam IMEM_BASE = 32'h00400000;
    localparam DMEM_BASE = 32'h10010000;

    localparam IMEM_WORDS = 36088;
    localparam DMEM_WORDS = 32768;

    localparam LINE_BITS  = BLOCK_SIZE * 8;
    localparam LINE_WORDS = BLOCK_SIZE / 4;

    localparam MAX_CYCLES       = 5000000;
    localparam POST_HALT_CYCLES = 2000;


    // ============================================================
    // Address to debug
    // ============================================================

    // First known failure in the FP add/multiply result section.
    localparam [31:0] WATCH_ADDR = 32'h10024D28;

    localparam integer WATCH_INDEX =
        (WATCH_ADDR - DMEM_BASE) >> 2;


    // ============================================================
    // Phase 6 result ranges
    // ============================================================

    localparam [31:0] MUL_DIV_START     = 32'h10020000;
    localparam [31:0] MUL_DIV_END       = 32'h100217FF;

    localparam [31:0] FP_MOVE_START     = 32'h10021800;
    localparam [31:0] FP_MOVE_END       = 32'h10022FFF;

    localparam [31:0] FP_CONVERT_START  = 32'h10023000;
    localparam [31:0] FP_CONVERT_END    = 32'h100247FF;

    localparam [31:0] FP_ARITH_START    = 32'h10024800;
    localparam [31:0] FP_ARITH_END      = 32'h10025FFF;

    localparam [31:0] FP_FUSED_START    = 32'h10026000;
    localparam [31:0] FP_FUSED_END      = 32'h100277FF;

    localparam [31:0] FP_DIVSQRT_START  = 32'h10027800;
    localparam [31:0] FP_DIVSQRT_END    = 32'h10028FFF;

    localparam [31:0] FP_CSR_START      = 32'h10029000;
    localparam [31:0] FP_CSR_END        = 32'h1002A7FF;

    localparam [31:0] MIXED_START       = 32'h1002A800;
    localparam [31:0] MIXED_END         = 32'h1002BFFF;

    localparam [31:0] CACHE_STALL_START = 32'h1002C000;
    localparam [31:0] CACHE_STALL_END   = 32'h1002D7FF;


    // ============================================================
    // Clock and reset
    // ============================================================

    reg i_clk;
    reg i_rst;

    initial begin
        i_clk = 1'b0;
        forever #5 i_clk = ~i_clk;
    end


    // ============================================================
    // Backing memories
    // ============================================================

    reg [31:0] imem [0:IMEM_WORDS-1];
    reg [31:0] dmem [0:DMEM_WORDS-1];

    reg [31:0] expected_dmem [0:DMEM_WORDS-1];


    // ============================================================
    // Instruction-memory interface
    // ============================================================

    wire                  o_imem_rd;
    wire [31:0]           o_imem_rd_addr;

    reg                   i_imem_valid;
    reg [LINE_BITS-1:0]   i_imem_rd_data;


    // ============================================================
    // Data-memory interface
    // ============================================================

    wire                  o_dmem_rd;
    wire [31:0]           o_dmem_rd_addr;

    reg                   i_dmem_valid;
    reg [LINE_BITS-1:0]   i_dmem_rd_data;

    wire                  o_dmem_wr;
    wire [31:0]           o_dmem_wr_addr;
    wire [LINE_BITS-1:0]  o_dmem_wr_data;
    wire [BLOCK_SIZE-1:0] o_dmem_wr_be;


    // ============================================================
    // Retire interface
    // ============================================================

    wire        o_retire_valid;
    wire [31:0] o_retire_inst;
    wire        o_retire_trap;
    wire        o_retire_halt;

    wire [4:0]  o_retire_rs1_raddr;
    wire [31:0] o_retire_rs1_rdata;

    wire [4:0]  o_retire_rs2_raddr;
    wire [31:0] o_retire_rs2_rdata;

    wire [4:0]  o_retire_rd_waddr;
    wire [31:0] o_retire_rd_wdata;

    wire [31:0] o_retire_pc;
    wire [31:0] o_retire_next_pc;

    wire [31:0] o_retire_dmem_addr;
    wire        o_retire_dmem_ren;
    wire        o_retire_dmem_wen;
    wire [3:0]  o_retire_dmem_mask;
    wire [31:0] o_retire_dmem_wdata;
    wire [31:0] o_retire_dmem_rdata;

    wire [4:0]  o_retire_frs1_raddr;
    wire [31:0] o_retire_frs1_rdata;

    wire [4:0]  o_retire_frs2_raddr;
    wire [31:0] o_retire_frs2_rdata;

    wire [4:0]  o_retire_frs3_raddr;
    wire [31:0] o_retire_frs3_rdata;

    wire        o_retire_frd_wen;
    wire [4:0]  o_retire_frd_waddr;
    wire [31:0] o_retire_frd_wdata;

    wire [4:0]  o_retire_fflags;


    // ============================================================
    // Processor
    // ============================================================

    hart #(
        .RESET_ADDR   (IMEM_BASE),
        .FWD_EN       (1),
        .BYPASS_EN    (1),
        .EVICT_POLICY (EVICT_POLICY),
        .NUM_WAYS     (NUM_WAYS),
        .CACHE_SIZE   (CACHE_SIZE),
        .BLOCK_SIZE   (BLOCK_SIZE),
        .PREFETCH_EN  (PREFETCH_EN)
    ) dut (
        .i_clk                (i_clk),
        .i_rst                (i_rst),

        .o_imem_rd            (o_imem_rd),
        .o_imem_rd_addr       (o_imem_rd_addr),
        .i_imem_valid         (i_imem_valid),
        .i_imem_rd_data       (i_imem_rd_data),

        .o_dmem_rd            (o_dmem_rd),
        .o_dmem_rd_addr       (o_dmem_rd_addr),
        .i_dmem_valid         (i_dmem_valid),
        .i_dmem_rd_data       (i_dmem_rd_data),

        .o_dmem_wr            (o_dmem_wr),
        .o_dmem_wr_addr       (o_dmem_wr_addr),
        .o_dmem_wr_data       (o_dmem_wr_data),
        .o_dmem_wr_be         (o_dmem_wr_be),

        .o_retire_valid       (o_retire_valid),
        .o_retire_inst        (o_retire_inst),
        .o_retire_trap        (o_retire_trap),
        .o_retire_halt        (o_retire_halt),

        .o_retire_rs1_raddr   (o_retire_rs1_raddr),
        .o_retire_rs1_rdata   (o_retire_rs1_rdata),

        .o_retire_rs2_raddr   (o_retire_rs2_raddr),
        .o_retire_rs2_rdata   (o_retire_rs2_rdata),

        .o_retire_rd_waddr    (o_retire_rd_waddr),
        .o_retire_rd_wdata    (o_retire_rd_wdata),

        .o_retire_pc          (o_retire_pc),
        .o_retire_next_pc     (o_retire_next_pc),

        .o_retire_dmem_addr   (o_retire_dmem_addr),
        .o_retire_dmem_ren    (o_retire_dmem_ren),
        .o_retire_dmem_wen    (o_retire_dmem_wen),
        .o_retire_dmem_mask   (o_retire_dmem_mask),
        .o_retire_dmem_wdata  (o_retire_dmem_wdata),
        .o_retire_dmem_rdata  (o_retire_dmem_rdata),

        .o_retire_frs1_raddr  (o_retire_frs1_raddr),
        .o_retire_frs1_rdata  (o_retire_frs1_rdata),

        .o_retire_frs2_raddr  (o_retire_frs2_raddr),
        .o_retire_frs2_rdata  (o_retire_frs2_rdata),

        .o_retire_frs3_raddr  (o_retire_frs3_raddr),
        .o_retire_frs3_rdata  (o_retire_frs3_rdata),

        .o_retire_frd_wen     (o_retire_frd_wen),
        .o_retire_frd_waddr   (o_retire_frd_waddr),
        .o_retire_frd_wdata   (o_retire_frd_wdata),

        .o_retire_fflags      (o_retire_fflags)
    );


    // ============================================================
    // Instruction-memory request pipeline
    // ============================================================

    reg        imem_req_valid [0:MEM_DELAY-1];
    reg [31:0] imem_req_addr  [0:MEM_DELAY-1];

    integer ip;
    integer iw;
    integer imem_index;

    always @(posedge i_clk) begin

        i_imem_valid <= 1'b0;

        if (imem_req_valid[MEM_DELAY-1]) begin

            for (
                iw = 0;
                iw < LINE_WORDS;
                iw = iw + 1
            ) begin

                imem_index =
                    ((imem_req_addr[MEM_DELAY-1] - IMEM_BASE) >> 2)
                    + iw;

                if (
                    (imem_index >= 0) &&
                    (imem_index < IMEM_WORDS)
                ) begin

                    i_imem_rd_data[iw*32 +: 32]
                        <= imem[imem_index];

                end
                else begin

                    i_imem_rd_data[iw*32 +: 32]
                        <= 32'h00000013;

                end

            end

            i_imem_valid <= 1'b1;

        end

        for (
            ip = MEM_DELAY-1;
            ip > 0;
            ip = ip - 1
        ) begin

            imem_req_valid[ip]
                <= imem_req_valid[ip-1];

            imem_req_addr[ip]
                <= imem_req_addr[ip-1];

        end

        imem_req_valid[0] <= o_imem_rd;
        imem_req_addr[0]  <= o_imem_rd_addr;

    end


    // ============================================================
    // Data-memory request pipeline
    // ============================================================

    reg        dmem_req_valid [0:MEM_DELAY-1];
    reg [31:0] dmem_req_addr  [0:MEM_DELAY-1];

    integer dp;
    integer dw;
    integer dmem_index;

    always @(posedge i_clk) begin

        i_dmem_valid <= 1'b0;

        if (dmem_req_valid[MEM_DELAY-1]) begin

            for (
                dw = 0;
                dw < LINE_WORDS;
                dw = dw + 1
            ) begin

                dmem_index =
                    ((dmem_req_addr[MEM_DELAY-1] - DMEM_BASE) >> 2)
                    + dw;

                if (
                    (dmem_index >= 0) &&
                    (dmem_index < DMEM_WORDS)
                ) begin

                    i_dmem_rd_data[dw*32 +: 32]
                        <= dmem[dmem_index];

                end
                else begin

                    i_dmem_rd_data[dw*32 +: 32]
                        <= 32'b0;

                end

            end

            i_dmem_valid <= 1'b1;

        end

        for (
            dp = MEM_DELAY-1;
            dp > 0;
            dp = dp - 1
        ) begin

            dmem_req_valid[dp]
                <= dmem_req_valid[dp-1];

            dmem_req_addr[dp]
                <= dmem_req_addr[dp-1];

        end

        dmem_req_valid[0] <= o_dmem_rd;
        dmem_req_addr[0]  <= o_dmem_rd_addr;

    end


    // ============================================================
    // Data-memory writes
    // ============================================================

    integer wb;
    integer write_byte_address;
    integer write_word_index;
    integer write_lane;

    always @(posedge i_clk) begin

        if (o_dmem_wr) begin

            for (
                wb = 0;
                wb < BLOCK_SIZE;
                wb = wb + 1
            ) begin

                if (o_dmem_wr_be[wb]) begin

                    write_byte_address =
                        o_dmem_wr_addr + wb;

                    write_word_index =
                        (write_byte_address - DMEM_BASE) >> 2;

                    write_lane =
                        (write_byte_address - DMEM_BASE) & 3;

                    if (
                        (write_word_index >= 0) &&
                        (write_word_index < DMEM_WORDS)
                    ) begin

                        case (write_lane)

                            0:
                                dmem[write_word_index][7:0]
                                    <= o_dmem_wr_data[wb*8 +: 8];

                            1:
                                dmem[write_word_index][15:8]
                                    <= o_dmem_wr_data[wb*8 +: 8];

                            2:
                                dmem[write_word_index][23:16]
                                    <= o_dmem_wr_data[wb*8 +: 8];

                            3:
                                dmem[write_word_index][31:24]
                                    <= o_dmem_wr_data[wb*8 +: 8];

                        endcase

                    end

                end

            end

        end

    end


    // ============================================================
    // Initialization
    // ============================================================

    integer k;

    initial begin

        i_rst = 1'b1;

        i_imem_valid   = 1'b0;
        i_imem_rd_data = {LINE_BITS{1'b0}};

        i_dmem_valid   = 1'b0;
        i_dmem_rd_data = {LINE_BITS{1'b0}};

        for (
            k = 0;
            k < MEM_DELAY;
            k = k + 1
        ) begin

            imem_req_valid[k] = 1'b0;
            imem_req_addr[k]  = 32'b0;

            dmem_req_valid[k] = 1'b0;
            dmem_req_addr[k]  = 32'b0;

        end

        for (
            k = 0;
            k < IMEM_WORDS;
            k = k + 1
        ) begin

            imem[k] = 32'h00000013;

        end

        for (
            k = 0;
            k < DMEM_WORDS;
            k = k + 1
        ) begin

            dmem[k]           = 32'b0;
            expected_dmem[k] = 32'b0;

        end

        $readmemh(
            "traces/random_program.hex",
            imem
        );

        $readmemh(
            "traces/random_dmem.hex",
            expected_dmem
        );

        repeat (5) @(posedge i_clk);

        i_rst = 1'b0;

        $display("");
        $display("========================================");
        $display("      EEL 4768 Phase 6 Testbench");
        $display("========================================");
        $display("Watching failing address %08x", WATCH_ADDR);
        $display("");

    end


    // ============================================================
    // Detect FP instructions
    // ============================================================

    wire [6:0] retire_opcode =
        o_retire_inst[6:0];

    wire retire_is_fp =
        (retire_opcode == 7'b1010011) ||
        (retire_opcode == 7'b1000011) ||
        (retire_opcode == 7'b1000111) ||
        (retire_opcode == 7'b1001011) ||
        (retire_opcode == 7'b1001111) ||
        (retire_opcode == 7'b0000111) ||
        (retire_opcode == 7'b0100111);


    // ============================================================
    // Recent FP instruction history
    // ============================================================

    localparam FP_HISTORY = 8;

    reg [31:0] hist_pc       [0:FP_HISTORY-1];
    reg [31:0] hist_inst     [0:FP_HISTORY-1];

    reg [4:0]  hist_frs1     [0:FP_HISTORY-1];
    reg [31:0] hist_frs1_val [0:FP_HISTORY-1];

    reg [4:0]  hist_frs2     [0:FP_HISTORY-1];
    reg [31:0] hist_frs2_val [0:FP_HISTORY-1];

    reg [4:0]  hist_frs3     [0:FP_HISTORY-1];
    reg [31:0] hist_frs3_val [0:FP_HISTORY-1];

    reg        hist_frd_wen  [0:FP_HISTORY-1];
    reg [4:0]  hist_frd      [0:FP_HISTORY-1];
    reg [31:0] hist_frd_val  [0:FP_HISTORY-1];

    reg [4:0]  hist_fflags   [0:FP_HISTORY-1];

    integer hist_ptr;
    integer hist_count;
    integer hist_i;
    integer hist_index;


    // ============================================================
    // Retirement monitoring and FP history
    // ============================================================

    integer retired;
    integer traps;

    initial begin

        retired    = 0;
        traps      = 0;

        hist_ptr   = 0;
        hist_count = 0;

    end

    always @(posedge i_clk) begin

        if (!i_rst && o_retire_valid) begin

            retired = retired + 1;

            if (o_retire_trap)
                traps = traps + 1;


            // Save every recently retired FP instruction.
            if (retire_is_fp) begin

                hist_pc[hist_ptr]
                    = o_retire_pc;

                hist_inst[hist_ptr]
                    = o_retire_inst;

                hist_frs1[hist_ptr]
                    = o_retire_frs1_raddr;

                hist_frs1_val[hist_ptr]
                    = o_retire_frs1_rdata;

                hist_frs2[hist_ptr]
                    = o_retire_frs2_raddr;

                hist_frs2_val[hist_ptr]
                    = o_retire_frs2_rdata;

                hist_frs3[hist_ptr]
                    = o_retire_frs3_raddr;

                hist_frs3_val[hist_ptr]
                    = o_retire_frs3_rdata;

                hist_frd_wen[hist_ptr]
                    = o_retire_frd_wen;

                hist_frd[hist_ptr]
                    = o_retire_frd_waddr;

                hist_frd_val[hist_ptr]
                    = o_retire_frd_wdata;

                hist_fflags[hist_ptr]
                    = o_retire_fflags;


                hist_ptr =
                    (hist_ptr + 1) % FP_HISTORY;

                if (hist_count < FP_HISTORY)
                    hist_count =
                        hist_count + 1;

            end


            // ====================================================
            // Watch the first known failing FP dump address
            // ====================================================

            if (
                o_retire_dmem_wen &&
                (o_retire_dmem_addr == WATCH_ADDR)
            ) begin

                $display("");
                $display("========================================");
                $display(" WATCH ADDRESS STORE DETECTED");
                $display("========================================");

                $display(
                    "Store PC       = %08x",
                    o_retire_pc
                );

                $display(
                    "Store INST     = %08x",
                    o_retire_inst
                );

                $display(
                    "Store address  = %08x",
                    o_retire_dmem_addr
                );

                $display(
                    "Store mask     = %b",
                    o_retire_dmem_mask
                );

                $display(
                    "Store value    = %08x",
                    o_retire_dmem_wdata
                );

                $display(
                    "Expected final = %08x",
                    expected_dmem[WATCH_INDEX]
                );

                $display("");
                $display("Recent FP instruction history:");
                $display("----------------------------------------");


                for (
                    hist_i = 0;
                    hist_i < hist_count;
                    hist_i = hist_i + 1
                ) begin

                    hist_index =
                        hist_ptr -
                        hist_count +
                        hist_i;

                    if (hist_index < 0)
                        hist_index =
                            hist_index +
                            FP_HISTORY;

                    $display(
                        "FP[%0d] PC=%08x INST=%08x",
                        hist_i,
                        hist_pc[hist_index],
                        hist_inst[hist_index]
                    );

                    $display(
                        "      fs1=f%0d value=%08x",
                        hist_frs1[hist_index],
                        hist_frs1_val[hist_index]
                    );

                    $display(
                        "      fs2=f%0d value=%08x",
                        hist_frs2[hist_index],
                        hist_frs2_val[hist_index]
                    );

                    $display(
                        "      fs3=f%0d value=%08x",
                        hist_frs3[hist_index],
                        hist_frs3_val[hist_index]
                    );

                    $display(
                        "      fd_wen=%b fd=f%0d result=%08x",
                        hist_frd_wen[hist_index],
                        hist_frd[hist_index],
                        hist_frd_val[hist_index]
                    );

                    $display(
                        "      fflags=%02x",
                        hist_fflags[hist_index]
                    );

                end

                $display("----------------------------------------");
                $display("");

            end


            // Show occasional progress only.
            if ((retired % 1000) == 0) begin

                $display(
                    "Progress: retired %0d instructions, PC=%08x",
                    retired,
                    o_retire_pc
                );

            end

        end

    end


    // ============================================================
    // Final mismatch counters
    // ============================================================

    integer mismatches;

    integer mismatch_muldiv;
    integer mismatch_move;
    integer mismatch_convert;
    integer mismatch_arith;
    integer mismatch_fused;
    integer mismatch_divsqrt;
    integer mismatch_csr;
    integer mismatch_mixed;
    integer mismatch_cache;
    integer mismatch_other;

    integer first_mismatches;
    integer compare_index;

    reg [31:0] compare_addr;


    // ============================================================
    // Final memory comparison
    // ============================================================

    initial begin

        wait (!i_rst);

        wait (
            o_retire_valid &&
            o_retire_halt
        );

        $display("");
        $display("Final ebreak retired.");

        repeat (POST_HALT_CYCLES)
            @(posedge i_clk);

        mismatches         = 0;

        mismatch_muldiv    = 0;
        mismatch_move      = 0;
        mismatch_convert   = 0;
        mismatch_arith     = 0;
        mismatch_fused     = 0;
        mismatch_divsqrt   = 0;
        mismatch_csr       = 0;
        mismatch_mixed     = 0;
        mismatch_cache     = 0;
        mismatch_other     = 0;

        first_mismatches   = 0;

        for (
            compare_index = 0;
            compare_index < DMEM_WORDS;
            compare_index = compare_index + 1
        ) begin

            compare_addr =
                DMEM_BASE +
                (compare_index * 4);

            if (
                dmem[compare_index] !==
                expected_dmem[compare_index]
            ) begin

                mismatches =
                    mismatches + 1;


                if (
                    (compare_addr >= MUL_DIV_START) &&
                    (compare_addr <= MUL_DIV_END)
                )
                    mismatch_muldiv =
                        mismatch_muldiv + 1;

                else if (
                    (compare_addr >= FP_MOVE_START) &&
                    (compare_addr <= FP_MOVE_END)
                )
                    mismatch_move =
                        mismatch_move + 1;

                else if (
                    (compare_addr >= FP_CONVERT_START) &&
                    (compare_addr <= FP_CONVERT_END)
                )
                    mismatch_convert =
                        mismatch_convert + 1;

                else if (
                    (compare_addr >= FP_ARITH_START) &&
                    (compare_addr <= FP_ARITH_END)
                )
                    mismatch_arith =
                        mismatch_arith + 1;

                else if (
                    (compare_addr >= FP_FUSED_START) &&
                    (compare_addr <= FP_FUSED_END)
                )
                    mismatch_fused =
                        mismatch_fused + 1;

                else if (
                    (compare_addr >= FP_DIVSQRT_START) &&
                    (compare_addr <= FP_DIVSQRT_END)
                )
                    mismatch_divsqrt =
                        mismatch_divsqrt + 1;

                else if (
                    (compare_addr >= FP_CSR_START) &&
                    (compare_addr <= FP_CSR_END)
                )
                    mismatch_csr =
                        mismatch_csr + 1;

                else if (
                    (compare_addr >= MIXED_START) &&
                    (compare_addr <= MIXED_END)
                )
                    mismatch_mixed =
                        mismatch_mixed + 1;

                else if (
                    (compare_addr >= CACHE_STALL_START) &&
                    (compare_addr <= CACHE_STALL_END)
                )
                    mismatch_cache =
                        mismatch_cache + 1;

                else
                    mismatch_other =
                        mismatch_other + 1;


                if (first_mismatches < 20) begin

                    $display(
                        "[FAIL] address=%08x expected=%08x got=%08x",
                        compare_addr,
                        expected_dmem[compare_index],
                        dmem[compare_index]
                    );

                    first_mismatches =
                        first_mismatches + 1;

                end

            end

        end


        // ========================================================
        // Final summary
        // ========================================================

        $display("");
        $display("========================================");
        $display("          PHASE 6 TEST SUMMARY");
        $display("========================================");

        $display(
            "Retired instructions : %0d",
            retired
        );

        $display(
            "Traps                : %0d",
            traps
        );

        $display(
            "Memory mismatches    : %0d",
            mismatches
        );

        $display("");
        $display("Mismatch breakdown:");
        $display("----------------------------------------");

        $display(
            "Multiply / divide    : %0d",
            mismatch_muldiv
        );

        $display(
            "FP move / compare    : %0d",
            mismatch_move
        );

        $display(
            "FP convert           : %0d",
            mismatch_convert
        );

        $display(
            "FP add / multiply    : %0d",
            mismatch_arith
        );

        $display(
            "FP fused             : %0d",
            mismatch_fused
        );

        $display(
            "FP divide / sqrt     : %0d",
            mismatch_divsqrt
        );

        $display(
            "FP CSR               : %0d",
            mismatch_csr
        );

        $display(
            "Mixed                : %0d",
            mismatch_mixed
        );

        $display(
            "Cache / stalls       : %0d",
            mismatch_cache
        );

        $display(
            "Other                : %0d",
            mismatch_other
        );

        $display("----------------------------------------");


        if (mismatches == 0) begin

            $display("");
            $display("========================================");
            $display("          ALL TESTS PASSED");
            $display("========================================");

        end
        else begin

            $display("");
            $display("========================================");
            $display("            TEST FAILED");
            $display("========================================");

        end

        $finish;

    end


    // ============================================================
    // Timeout
    // ============================================================

    integer cycle_count;

    initial begin

        cycle_count = 0;

        wait (!i_rst);

        while (cycle_count < MAX_CYCLES) begin

            @(posedge i_clk);

            cycle_count =
                cycle_count + 1;

        end

        $display("");
        $display("========================================");
        $display("ERROR: simulation timed out.");

        $display(
            "Retired instructions before timeout: %0d",
            retired
        );

        $display("========================================");

        $finish;

    end

endmodule

`default_nettype wire
