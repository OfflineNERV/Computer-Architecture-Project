`default_nettype none

// The arithmetic logic unit (ALU) is responsible for performing the core
// calculations of the processor. It takes two 32-bit operands and outputs
// a 32 bit result based on the selection operation - addition, comparison,
// shift, or logical operation. This ALU is a purely combinational block, so
// you should not attempt to add any registers or pipeline it.
module alu (
    // Major operation selection.
    // 3'b000: addition/subtraction if `i_sub` asserted
    // 3'b001: shift left logical
    // 3'b010: set less than
    // 3'b011: set less than unsigned
    // 3'b100: exclusive or
    // 3'b101: shift right logical/arithmetic if `i_arith` asserted
    // 3'b110: or
    // 3'b111: and
    input  wire [ 2:0] i_opsel,
    // When asserted, addition operations should subtract instead.
    // This is only used for `i_opsel == 3'b000` (addition/subtraction).
    input  wire        i_sub,
    // When asserted, comparison operations should be treated as unsigned.
    // This is only used for branch comparisons, as the set less than unsigned
    // mode is already specified by `i_opsel`. For branch operations, the ALU
    // result is not used, only the comparison results.
    input  wire        i_unsigned,
    // When asserted, right shifts should be treated as arithmetic instead of
    // logical. This is only used for `i_opsel == 3'b101` (shift right).
    input  wire        i_arith,
    // First 32-bit input operand.
    input  wire [31:0] i_op1,
    // Second 32-bit input operand.
    input  wire [31:0] i_op2,
    // 32-bit output result. Any carry out (from addition) should be ignored.
    output wire [31:0] o_result,
    // Equality result. This is used downstream to determine if a
    // branch should be taken.
    output wire        o_eq,
    // Set less than result. This is used downstream to determine if a
    // branch should be taken.
    output wire        o_slt
    );
    // Your implementation goes under here
    // ---------------------------------------------------
    // Add / Sub : 2's complement Lookahead Carry Adder

    wire [31:0] add_b; // 32 bit wire
    wire        add_cin; // 1 bit wire

    // for subtraction we need two's complement
    assign add_b   = i_sub ? ~i_op2 : i_op2; 
    assign add_cin = i_sub; // +1 for subtraction

    // Generate and propagate bits
    wire [31:0] g;
    wire [31:0] p;

    assign g = i_op1 & add_b; // will generate a carry 
    assign p = i_op1 ^ add_b; // will pass incoming carry


    // Carry signals
    wire [32:0] c; // carry could also come out of MSB
    assign c[0] = add_cin; // initial carry is 0 if add, 1 if sub

    // bits 0-3
    // check if the bit generates or passes an incoming carry
    assign c[1] = g[0] |
                  (p[0] & c[0]);

    assign c[2] = g[1] |
                  (p[1] & g[0]) |
                  (p[1] & p[0] & c[0]);

    assign c[3] = g[2] |
                  (p[2] & g[1]) |
                  (p[2] & p[1] & g[0]) |
                  (p[2] & p[1] & p[0] & c[0]);

    assign c[4] = g[3] |
                  (p[3] & g[2]) |
                  (p[3] & p[2] & g[1]) |
                  (p[3] & p[2] & p[1] & g[0]) |
                  (p[3] & p[2] & p[1] & p[0] & c[0]);

    // bits 4-7
    assign c[5] = g[4] |
                  (p[4] & c[4]);

    assign c[6] = g[5] |
                  (p[5] & g[4]) |
                  (p[5] & p[4] & c[4]);

    assign c[7] = g[6] |
                  (p[6] & g[5]) |
                  (p[6] & p[5] & g[4]) |
                  (p[6] & p[5] & p[4] & c[4]);

    assign c[8] = g[7] |
                  (p[7] & g[6]) |
                  (p[7] & p[6] & g[5]) |
                  (p[7] & p[6] & p[5] & g[4]) |
                  (p[7] & p[6] & p[5] & p[4] & c[4]);

    // bits 8-11
    assign c[9] = g[8] |
                  (p[8] & c[8]);

    assign c[10] = g[9] |
                   (p[9] & g[8]) |
                   (p[9] & p[8] & c[8]);

    assign c[11] = g[10] |
                   (p[10] & g[9]) |
                   (p[10] & p[9] & g[8]) |
                   (p[10] & p[9] & p[8] & c[8]);

    assign c[12] = g[11] |
                   (p[11] & g[10]) |
                   (p[11] & p[10] & g[9]) |
                   (p[11] & p[10] & p[9] & g[8]) |
                   (p[11] & p[10] & p[9] & p[8] & c[8]);

    // bits 12-15
    assign c[13] = g[12] |
                   (p[12] & c[12]);

    assign c[14] = g[13] |
                   (p[13] & g[12]) |
                   (p[13] & p[12] & c[12]);

    assign c[15] = g[14] |
                   (p[14] & g[13]) |
                   (p[14] & p[13] & g[12]) |
                   (p[14] & p[13] & p[12] & c[12]);

    assign c[16] = g[15] |
                   (p[15] & g[14]) |
                   (p[15] & p[14] & g[13]) |
                   (p[15] & p[14] & p[13] & g[12]) |
                   (p[15] & p[14] & p[13] & p[12] & c[12]);

    // bits 16-19
    assign c[17] = g[16] |
                   (p[16] & c[16]);

    assign c[18] = g[17] |
                   (p[17] & g[16]) |
                   (p[17] & p[16] & c[16]);

    assign c[19] = g[18] |
                   (p[18] & g[17]) |
                   (p[18] & p[17] & g[16]) |
                   (p[18] & p[17] & p[16] & c[16]);

    assign c[20] = g[19] |
                   (p[19] & g[18]) |
                   (p[19] & p[18] & g[17]) |
                   (p[19] & p[18] & p[17] & g[16]) |
                   (p[19] & p[18] & p[17] & p[16] & c[16]);

    // bits 20-23
    assign c[21] = g[20] |
                   (p[20] & c[20]);

    assign c[22] = g[21] |
                   (p[21] & g[20]) |
                   (p[21] & p[20] & c[20]);

    assign c[23] = g[22] |
                   (p[22] & g[21]) |
                   (p[22] & p[21] & g[20]) |
                   (p[22] & p[21] & p[20] & c[20]);

    assign c[24] = g[23] |
                   (p[23] & g[22]) |
                   (p[23] & p[22] & g[21]) |
                   (p[23] & p[22] & p[21] & g[20]) |
                   (p[23] & p[22] & p[21] & p[20] & c[20]);

    // bits 24-27
    assign c[25] = g[24] |
                   (p[24] & c[24]);

    assign c[26] = g[25] |
                   (p[25] & g[24]) |
                   (p[25] & p[24] & c[24]);

    assign c[27] = g[26] |
                   (p[26] & g[25]) |
                   (p[26] & p[25] & g[24]) |
                   (p[26] & p[25] & p[24] & c[24]);

    assign c[28] = g[27] |
                   (p[27] & g[26]) |
                   (p[27] & p[26] & g[25]) |
                   (p[27] & p[26] & p[25] & g[24]) |
                   (p[27] & p[26] & p[25] & p[24] & c[24]);

    // bits 28-31
    assign c[29] = g[28] |
                   (p[28] & c[28]);

    assign c[30] = g[29] |
                   (p[29] & g[28]) |
                   (p[29] & p[28] & c[28]);

    assign c[31] = g[30] |
                   (p[30] & g[29]) |
                   (p[30] & p[29] & g[28]) |
                   (p[30] & p[29] & p[28] & c[28]);

    assign c[32] = g[31] |
                   (p[31] & g[30]) |
                   (p[31] & p[30] & g[29]) |
                   (p[31] & p[30] & p[29] & g[28]) |
                   (p[31] & p[30] & p[29] & p[28] & c[28]);

    wire [31:0] add_result;
    assign add_result = p ^ c[31:0];


    // SLL: Barrel Shifter
    wire [31:0] sll_1; // 2^0
    wire [31:0] sll_2; // 2^1
    wire [31:0] sll_4;
    wire [31:0] sll_8;
    wire [31:0] sll_16;

    // checks bit in ith position for all 5 positions and assigns values based on the previous ones
    assign sll_1  = i_op2[0] ? {i_op1[30:0], 1'b0} : i_op1;
    assign sll_2  = i_op2[1] ? {sll_1[29:0], 2'b0} : sll_1;
    assign sll_4  = i_op2[2] ? {sll_2[27:0], 4'b0} : sll_2;
    assign sll_8  = i_op2[3] ? {sll_4[23:0], 8'b0} : sll_4;
    assign sll_16 = i_op2[4] ? {sll_8[15:0], 16'b0} : sll_8;

    wire [31:0] sll_result;
    assign sll_result = sll_16;


    // SRL: Barrel Shifter
    wire [31:0] srl_1;
    wire [31:0] srl_2;
    wire [31:0] srl_4;
    wire [31:0] srl_8;
    wire [31:0] srl_16;

    assign srl_1  = i_op2[0] ? {1'b0, i_op1[31:1]} : i_op1;
    assign srl_2  = i_op2[1] ? {2'b0, srl_1[31:2]} : srl_1;
    assign srl_4  = i_op2[2] ? {4'b0, srl_2[31:4]} : srl_2;
    assign srl_8  = i_op2[3] ? {8'b0, srl_4[31:8]} : srl_4;
    assign srl_16 = i_op2[4] ? {16'b0, srl_8[31:16]} : srl_8;


    // SRA : Barrel Shifter
    wire [31:0] sra_1;
    wire [31:0] sra_2;
    wire [31:0] sra_4;
    wire [31:0] sra_8;
    wire [31:0] sra_16;

    // shifts right copying the msb
    assign sra_1 = i_op2[0] ? {{1{i_op1[31]}}, i_op1[31:1]} : i_op1;
    assign sra_2 = i_op2[1] ? {{2{sra_1[31]}}, sra_1[31:2]} : sra_1;
    assign sra_4 = i_op2[2] ? {{4{sra_2[31]}}, sra_2[31:4]} : sra_2;
    assign sra_8 = i_op2[3] ? {{8{sra_4[31]}}, sra_4[31:8]} : sra_4;
    assign sra_16 = i_op2[4] ? {{16{sra_8[31]}}, sra_8[31:16]} : sra_8;

    wire [31:0] right_shift_result;
    assign right_shift_result = i_arith ? sra_16 : srl_16;

    // SLT / SLTU: Comparators
    wire unsigned_less;
    wire signed_less;
    wire less_result; // changes to match traces


    assign unsigned_less = i_op1 < i_op2;
    // if the numbers have different MSBs then use i_op1[31] bit as the answer
    // if they have the same MSB we can compare them without the sign
    assign signed_less = (i_op1[31] != i_op2[31]) ? i_op1[31] : unsigned_less; 

    // choose signed or unsigned based on i_unsigned
    assign less_result = i_unsigned ? unsigned_less : signed_less;

    // Branch comparison
    assign o_eq = (i_op1 == i_op2);
    assign o_slt = less_result;

    // SLT / SLTU ALU results
    wire [31:0] slt_result;
    wire [31:0] sltu_result;

    assign slt_result  = {31'b0, less_result}; // 31 0s + less_result
    assign sltu_result = {31'b0, less_result};


    // Bitwise operations
    wire [31:0] xor_result;
    wire [31:0] or_result;
    wire [31:0] and_result;

    assign xor_result = i_op1 ^ i_op2;
    assign or_result  = i_op1 | i_op2;
    assign and_result = i_op1 & i_op2;


    // ALU operation selection
    assign o_result =
        (i_opsel == 3'b000) ? add_result :
        (i_opsel == 3'b001) ? sll_result :
        (i_opsel == 3'b010) ? slt_result :
        (i_opsel == 3'b011) ? sltu_result :
        (i_opsel == 3'b100) ? xor_result :
        (i_opsel == 3'b101) ? right_shift_result :
        (i_opsel == 3'b110) ? or_result :
                              and_result;

endmodule

`default_nettype wire
