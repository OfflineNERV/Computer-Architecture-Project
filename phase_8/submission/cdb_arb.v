`default_nettype none

// Single-CDB age arbiter: at most one of the INT (ALU), FP and load results
// is granted the common data bus each cycle. The oldest ROB entry wins, where
// age = (tag - rob_head) modulo the ROB size (smaller = older). The ROB size
// is 2**TAG_W, so the subtraction wraps naturally.
//
// Ties (only possible if two requesters present the same tag, which a correct
// design never does) are broken INT > FP > LD so the grants stay mutually
// exclusive no matter what.
//
// Purely combinational; the registered CDB lives in the hart.
module cdb_arb #(
    parameter TAG_W = 3
) (
    input  wire [TAG_W-1:0] i_rob_head,

    input  wire             i_int_v,
    input  wire [TAG_W-1:0] i_int_tag,
    input  wire [31:0]      i_int_value,

    input  wire             i_fp_v,
    input  wire [TAG_W-1:0] i_fp_tag,
    input  wire [31:0]      i_fp_value,

    input  wire             i_ld_v,
    input  wire [TAG_W-1:0] i_ld_tag,
    input  wire [31:0]      i_ld_value,

    output wire             o_int_grant,
    output wire             o_fp_grant,
    output wire             o_ld_grant,

    output wire             o_cdb_valid,
    output wire [TAG_W-1:0] o_cdb_tag,
    output wire [31:0]      o_cdb_value
);

    wire [TAG_W-1:0] age_i = i_int_tag - i_rob_head;
    wire [TAG_W-1:0] age_f = i_fp_tag  - i_rob_head;
    wire [TAG_W-1:0] age_l = i_ld_tag  - i_rob_head;

    assign o_int_grant = i_int_v &
                         (~i_fp_v | (age_i <= age_f)) &
                         (~i_ld_v | (age_i <= age_l));

    assign o_fp_grant  = i_fp_v &
                         (~i_int_v | (age_f <  age_i)) &
                         (~i_ld_v  | (age_f <= age_l));

    assign o_ld_grant  = i_ld_v &
                         (~i_int_v | (age_l <  age_i)) &
                         (~i_fp_v  | (age_l <  age_f));

    assign o_cdb_valid = o_int_grant | o_fp_grant | o_ld_grant;

    assign o_cdb_tag   = o_int_grant ? i_int_tag :
                         o_fp_grant  ? i_fp_tag  : i_ld_tag;

    assign o_cdb_value = o_int_grant ? i_int_value :
                         o_fp_grant  ? i_fp_value  : i_ld_value;

endmodule

`default_nettype wire
