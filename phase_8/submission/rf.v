`default_nettype none

// The register file is effectively a single cycle memory with 32-bit words
// and depth 32. It has two asynchronous read ports, allowing two independent
// registers to be read at the same time combinationally, and one synchronous
// write port, allowing a register to be written to on the next clock edge.
//
// The register `x0` is hardwired to zero.
// NOTE: This can be implemented either by silently discarding writesto
// address 5'd0, or by muxing the output to zero when reading from that
// address.
//
// Phase 6: the same module also holds the 32 floating-point registers
// f0-f31, with three read ports (the fused multiply-add instructions read
// rs3) and a write port with an explicit write enable. Unlike x0, f0 is an
// ordinary register, so address 5'd0 cannot mean "no write" there.

module rf #(
    // When this parameter is set to 1, "RF bypass" mode is enabled. This
    // allows data at the write port to be observed at the read ports
    // immediately without having to wait for the next clock edge. This is
    // a common forwarding optimization in a pipelined core (phase 5), but will
    // cause a single-cycle processor to behave incorrectly. You are required
    // to implement and test both modes. In phase 4, you will disable this
    // parameter, before enabling it in phase 6.
    parameter BYPASS_EN = 0
) (
    // Global clock.
    input  wire        i_clk,
    // Synchronous active-high reset.
    input  wire        i_rst,
    // Both read register ports are asynchronous (zero-cycle). That is, read
    // data is visible combinationally without having to wait for a clock.
    //
    // The read ports are *independent* and can read two different registers
    // (but of course, also the same register if needed).
    //
    // Register `x0` is hardwired to zero, so reading from address 5'd0
    // should always return 32'd0 on either port regardless of any writes.
    //
    // Register read port 1, with input address [0, 31] and output data.
    input  wire [ 4:0] i_rs1_raddr,
    output wire [31:0] o_rs1_rdata,
    // Register read port 2, with input address [0, 31] and output data.
    input  wire [ 4:0] i_rs2_raddr,
    output wire [31:0] o_rs2_rdata,
    // The register write port is synchronous. When write is enabled, the
    // data at the write port will be written to the specified register
    // at the next clock edge. When the writen enable is low, the register
    // file should remain unchanged at the clock edge.
    //
    // Write register enable, address [0, 31] and input data.
    input  wire [ 4:0] i_rd_waddr,
    input  wire [31:0] i_rd_wdata,
    // Floating-point read ports 1-3, with input address [0, 31] and output
    // data. All three are asynchronous and independent, like the integer
    // ports. f0 is an ordinary register.
    input  wire [ 4:0] i_frs1_raddr,
    output wire [31:0] o_frs1_rdata,
    input  wire [ 4:0] i_frs2_raddr,
    output wire [31:0] o_frs2_rdata,
    input  wire [ 4:0] i_frs3_raddr,
    output wire [31:0] o_frs3_rdata,
    // Floating-point write port: synchronous, written at the next clock edge
    // when the write enable is high (any address, f0 included).
    input  wire        i_frd_wen,
    input  wire [ 4:0] i_frd_waddr,
    input  wire [31:0] i_frd_wdata
);

    // Storage for x1..x31. x0 is not stored -- it is hardwired to zero on
    // both the read and write side, so nothing ever needs to be allocated
    // for it.
    reg [31:0] xregs [31:0];

    // 32 fp registers
    reg [31:0] fregs [31:0];

    // int
    // One clocked always block per register, built with a generate loop
    // (elaboration-time unrolling, not a procedural loop). Each register
    // is written on its own clock edge when it is both the target address
    // and not x0.
    genvar xi;
    always @(posedge i_clk) begin
        xregs[0] <= 32'b0;
    end
    generate
        for (xi = 1; xi < 32; xi = xi + 1) begin : integer_regs
            localparam [4:0] XI = xi;
            always @(posedge i_clk) begin
                if (i_rst)
                    xregs[xi] <= 32'b0;
                else if (i_rd_waddr == XI)
                    xregs[xi] <= i_rd_wdata;
            end
        end
    endgenerate

    // fp
    genvar fi;
    generate
        for (fi = 0; fi < 32; fi = fi + 1) begin : floating_regs
            localparam [4:0] FI = fi;
            always @(posedge i_clk) begin
                if (i_rst)
                    fregs[fi] <= 32'b0;
                else if (i_frd_wen && (i_frd_waddr == FI))
                    fregs[fi] <= i_frd_wdata;
            end
        end
    endgenerate

    // Asynchronous, optionally-bypassed reads. Reading x0 always returns
    // zero regardless of any pending write. BYPASS_EN is a compile-time
    // constant, so when it is 0 the bypass term collapses away entirely.
    wire x1_bypass = (BYPASS_EN != 0) && (i_rd_waddr != 5'd0) &&
                     (i_rd_waddr == i_rs1_raddr);
    wire x2_bypass = (BYPASS_EN != 0) && (i_rd_waddr != 5'd0) &&
                     (i_rd_waddr == i_rs2_raddr);

    wire [4:0] x1_ridx = (i_rs1_raddr == 5'd0) ? 5'd1 : i_rs1_raddr;
    wire [4:0] x2_ridx = (i_rs2_raddr == 5'd0) ? 5'd1 : i_rs2_raddr;

    assign o_rs1_rdata = (i_rs1_raddr == 5'd0) ? 32'b0 :
                         x1_bypass ? i_rd_wdata : xregs[x1_ridx];
    assign o_rs2_rdata = (i_rs2_raddr == 5'd0) ? 32'b0 :
                         x2_bypass ? i_rd_wdata : xregs[x2_ridx];

    wire f1_bypass = (BYPASS_EN != 0) && i_frd_wen &&
                     (i_frd_waddr == i_frs1_raddr);
    wire f2_bypass = (BYPASS_EN != 0) && i_frd_wen &&
                     (i_frd_waddr == i_frs2_raddr);
    wire f3_bypass = (BYPASS_EN != 0) && i_frd_wen &&
                     (i_frd_waddr == i_frs3_raddr);

    // fp read ports
    assign o_frs1_rdata = f1_bypass ? i_frd_wdata : fregs[i_frs1_raddr];
    assign o_frs2_rdata = f2_bypass ? i_frd_wdata : fregs[i_frs2_raddr];
    assign o_frs3_rdata = f3_bypass ? i_frd_wdata : fregs[i_frs3_raddr];

endmodule

`default_nettype wire
