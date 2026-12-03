`default_nettype none

// Register Alias Table (rename map) for one register class.
//
// Each architectural register maps to {busy, ROB tag} of the in-flight
// instruction that will produce its next value. busy = 0 means the value
// lives in the architectural register file.
//
// Instantiate once for the integer registers (ZERO_REG = 1, x0 is never
// renamed) and once for the floating-point registers (ZERO_REG = 0, f0 is an
// ordinary register).
//
// Lookups are combinational and return the mapping as it stands this cycle
// (before this cycle's alloc / commit take effect).
//
// Update priority on the same register in the same cycle:
//   1. alloc  (new rename at issue)  wins
//   2. commit (clears the mapping only if it still points at the committing
//              tag, so a younger rename of the same register is preserved)
module rat #(
    parameter TAG_W    = 3,
    parameter ZERO_REG = 1
) (
    input  wire             i_clk,
    input  wire             i_rst,

    // Three lookup ports (rs3 is only used by the FP fused multiply-add ops).
    input  wire [4:0]       i_rs1_addr,
    output wire             o_rs1_busy,
    output wire [TAG_W-1:0] o_rs1_tag,
    input  wire [4:0]       i_rs2_addr,
    output wire             o_rs2_busy,
    output wire [TAG_W-1:0] o_rs2_tag,
    input  wire [4:0]       i_rs3_addr,
    output wire             o_rs3_busy,
    output wire [TAG_W-1:0] o_rs3_tag,

    // Rename at issue: rd now waits for ROB entry i_alloc_tag.
    input  wire             i_alloc_en,
    input  wire [4:0]       i_alloc_rd,
    input  wire [TAG_W-1:0] i_alloc_tag,

    // Commit from the ROB head: clear rd's mapping if it still holds this tag.
    input  wire             i_commit_en,
    input  wire [4:0]       i_commit_rd,
    input  wire [TAG_W-1:0] i_commit_tag
);

    reg                busy_arr [0:31];
    reg [TAG_W-1:0]    tag_arr  [0:31];

    genvar ri;
    generate
        for (ri = 0; ri < 32; ri = ri + 1) begin : rat_entries
            localparam [4:0] RI = ri;
            wire writable   = (ZERO_REG == 0) || (RI != 5'd0);
            wire alloc_hit  = i_alloc_en && writable && (i_alloc_rd == RI);
            wire commit_hit = i_commit_en && writable && (i_commit_rd == RI) &&
                              busy_arr[ri] && (tag_arr[ri] == i_commit_tag);
            always @(posedge i_clk) begin
                if (i_rst) begin
                    busy_arr[ri] <= 1'b0;
                    tag_arr[ri]  <= {TAG_W{1'b0}};
                end else if (alloc_hit) begin
                    busy_arr[ri] <= 1'b1;
                    tag_arr[ri]  <= i_alloc_tag;
                end else if (commit_hit) begin
                    busy_arr[ri] <= 1'b0;
                end
            end
        end
    endgenerate

    wire rs1_zero = (ZERO_REG != 0) && (i_rs1_addr == 5'd0);
    wire rs2_zero = (ZERO_REG != 0) && (i_rs2_addr == 5'd0);
    wire rs3_zero = (ZERO_REG != 0) && (i_rs3_addr == 5'd0);

    assign o_rs1_busy = rs1_zero ? 1'b0 : busy_arr[i_rs1_addr];
    assign o_rs1_tag  = tag_arr[i_rs1_addr];
    assign o_rs2_busy = rs2_zero ? 1'b0 : busy_arr[i_rs2_addr];
    assign o_rs2_tag  = tag_arr[i_rs2_addr];
    assign o_rs3_busy = rs3_zero ? 1'b0 : busy_arr[i_rs3_addr];
    assign o_rs3_tag  = tag_arr[i_rs3_addr];

endmodule

`default_nettype wire
