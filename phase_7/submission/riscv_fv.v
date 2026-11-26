// Graded FV harness for cdb_arb and rat (SymbiYosys, BMC).
// The shipped riscv_fv.sby reads this file with `read -sv`, which does not
// define FORMAL by itself, so define it here to keep the asserts compiled.

`ifdef YOSYS
  `ifndef FORMAL
    `define FORMAL
  `endif
`endif

`default_nettype none

module riscv_fv (
    input wire        i_clk,
    input wire        i_rst,

    // ---- cdb_arb stimulus (free inputs) ----
    input wire [2:0]  i_rob_head,
    input wire        i_int_v,
    input wire [2:0]  i_int_tag,
    input wire [31:0] i_int_value,
    input wire        i_fp_v,
    input wire [2:0]  i_fp_tag,
    input wire [31:0] i_fp_value,
    input wire        i_ld_v,
    input wire [2:0]  i_ld_tag,
    input wire [31:0] i_ld_value,

    // ---- rat stimulus (free inputs) ----
    input wire [4:0]  i_rs1_addr,
    input wire [4:0]  i_rs2_addr,
    input wire [4:0]  i_rs3_addr,
    input wire        i_alloc_en,
    input wire [4:0]  i_alloc_rd,
    input wire [2:0]  i_alloc_tag,
    input wire        i_commit_en,
    input wire [4:0]  i_commit_rd,
    input wire [2:0]  i_commit_tag
);

    // ------------------------------------------------------------------
    // DUT: cdb_arb
    // ------------------------------------------------------------------
    wire        o_int_grant, o_fp_grant, o_ld_grant, o_cdb_valid;
    wire [2:0]  o_cdb_tag;
    wire [31:0] o_cdb_value;

    cdb_arb #(.TAG_W(3)) dut_cdb (
        .i_rob_head (i_rob_head),
        .i_int_v    (i_int_v),
        .i_int_tag  (i_int_tag),
        .i_int_value(i_int_value),
        .i_fp_v     (i_fp_v),
        .i_fp_tag   (i_fp_tag),
        .i_fp_value (i_fp_value),
        .i_ld_v     (i_ld_v),
        .i_ld_tag   (i_ld_tag),
        .i_ld_value (i_ld_value),
        .o_int_grant(o_int_grant),
        .o_fp_grant (o_fp_grant),
        .o_ld_grant (o_ld_grant),
        .o_cdb_valid(o_cdb_valid),
        .o_cdb_tag  (o_cdb_tag),
        .o_cdb_value(o_cdb_value)
    );

    // ------------------------------------------------------------------
    // DUT: rat (integer flavour: x0 is never renamed)
    // ------------------------------------------------------------------
    wire       o_rs1_busy, o_rs2_busy, o_rs3_busy;
    wire [2:0] o_rs1_tag,  o_rs2_tag,  o_rs3_tag;

    rat #(.TAG_W(3), .ZERO_REG(1)) dut_rat (
        .i_clk       (i_clk),
        .i_rst       (i_rst),
        .i_rs1_addr  (i_rs1_addr),
        .o_rs1_busy  (o_rs1_busy),
        .o_rs1_tag   (o_rs1_tag),
        .i_rs2_addr  (i_rs2_addr),
        .o_rs2_busy  (o_rs2_busy),
        .o_rs2_tag   (o_rs2_tag),
        .i_rs3_addr  (i_rs3_addr),
        .o_rs3_busy  (o_rs3_busy),
        .o_rs3_tag   (o_rs3_tag),
        .i_alloc_en  (i_alloc_en),
        .i_alloc_rd  (i_alloc_rd),
        .i_alloc_tag (i_alloc_tag),
        .i_commit_en (i_commit_en),
        .i_commit_rd (i_commit_rd),
        .i_commit_tag(i_commit_tag)
    );

`ifdef FORMAL
    // ------------------------------------------------------------------
    // Environment: the design starts in reset.
    // ------------------------------------------------------------------
    reg f_init = 1'b1;
    always @(posedge i_clk) f_init <= 1'b0;
    always @(*) begin
        if (f_init)
            assume (i_rst);
    end

    // ------------------------------------------------------------------
    // cdb_arb properties (combinational)
    // ------------------------------------------------------------------
    wire [2:0] age_i = i_int_tag - i_rob_head;
    wire [2:0] age_f = i_fp_tag  - i_rob_head;
    wire [2:0] age_l = i_ld_tag  - i_rob_head;
    wire       any_req = i_int_v | i_fp_v | i_ld_v;

    always @(*) begin
        // mutual exclusion: at most one grant per cycle
        assert (!(o_int_grant && o_fp_grant));
        assert (!(o_int_grant && o_ld_grant));
        assert (!(o_fp_grant  && o_ld_grant));
        // grant only to a requester
        assert (!o_int_grant || i_int_v);
        assert (!o_fp_grant  || i_fp_v);
        assert (!o_ld_grant  || i_ld_v);
        // work conserving: any request produces a grant, and vice versa
        assert (any_req == o_cdb_valid);
        assert (o_cdb_valid == (o_int_grant | o_fp_grant | o_ld_grant));
        // broadcast tag/value are those of the granted requester
        assert (!o_int_grant || (o_cdb_tag == i_int_tag && o_cdb_value == i_int_value));
        assert (!o_fp_grant  || (o_cdb_tag == i_fp_tag  && o_cdb_value == i_fp_value));
        assert (!o_ld_grant  || (o_cdb_tag == i_ld_tag  && o_cdb_value == i_ld_value));
        // oldest wins: a granted requester is never younger than another requester
        assert (!(o_int_grant && i_fp_v) || (age_i <= age_f));
        assert (!(o_int_grant && i_ld_v) || (age_i <= age_l));
        assert (!(o_fp_grant  && i_int_v) || (age_f <  age_i));
        assert (!(o_fp_grant  && i_ld_v)  || (age_f <= age_l));
        assert (!(o_ld_grant  && i_int_v) || (age_l <  age_i));
        assert (!(o_ld_grant  && i_fp_v)  || (age_l <  age_f));
    end

    // ------------------------------------------------------------------
    // rat properties
    // Track one arbitrary-but-fixed register with a shadow model.
    // ------------------------------------------------------------------
    (* anyconst *) reg [4:0] f_reg;

    reg       f_busy = 1'b0;
    reg [2:0] f_tag  = 3'd0;
    reg       f_rst_q = 1'b1;
    reg       f_alloc_q = 1'b0;
    reg [2:0] f_alloc_tag_q = 3'd0;

    wire f_alloc_hit  = i_alloc_en && (i_alloc_rd == f_reg) && (f_reg != 5'd0);
    wire f_commit_hit = i_commit_en && (i_commit_rd == f_reg) && f_busy &&
                        (f_tag == i_commit_tag);

    always @(posedge i_clk) begin
        f_rst_q       <= i_rst;
        f_alloc_q     <= f_alloc_hit && !i_rst;
        f_alloc_tag_q <= i_alloc_tag;
        if (i_rst) begin
            f_busy <= 1'b0;
        end else if (f_alloc_hit) begin
            f_busy <= 1'b1;
            f_tag  <= i_alloc_tag;
        end else if (f_commit_hit) begin
            f_busy <= 1'b0;
        end
    end

    always @(*) begin
        if (!f_init) begin
            // x0 is never renamed
            assert (!(i_rs1_addr == 5'd0) || !o_rs1_busy);
            assert (!(i_rs2_addr == 5'd0) || !o_rs2_busy);
            assert (!(i_rs3_addr == 5'd0) || !o_rs3_busy);

            // one cycle after reset, nothing is renamed
            assert (!f_rst_q || !o_rs1_busy);
            assert (!f_rst_q || !o_rs2_busy);
            assert (!f_rst_q || !o_rs3_busy);

            // all three lookup ports agree with the shadow model
            assert (!(i_rs1_addr == f_reg) || (o_rs1_busy == f_busy));
            assert (!(i_rs2_addr == f_reg) || (o_rs2_busy == f_busy));
            assert (!(i_rs3_addr == f_reg) || (o_rs3_busy == f_busy));
            assert (!(i_rs1_addr == f_reg && f_busy) || (o_rs1_tag == f_tag));
            assert (!(i_rs2_addr == f_reg && f_busy) || (o_rs2_tag == f_tag));
            assert (!(i_rs3_addr == f_reg && f_busy) || (o_rs3_tag == f_tag));

            // a rename made last cycle is visible now with the allocated tag
            assert (!(f_alloc_q && i_rs1_addr == f_reg) ||
                    (o_rs1_busy && o_rs1_tag == f_alloc_tag_q));
        end
    end
`endif

endmodule

`default_nettype wire
