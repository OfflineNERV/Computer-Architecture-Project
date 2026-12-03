`default_nettype none

// The floating-point unit implements the RISC-V F extension (single
// precision, IEEE 754-2008) and the Zicsr instructions for its control and
// status register fcsr. It sits in the execute stage beside the ALU and the
// multiply/divide unit, and decodes the details of its own instructions from
// the instruction word.
//
// It owns all F-extension state: fcsr, holding the dynamic rounding mode frm
// (fcsr[7:5]) and the accrued exception flags fflags (fcsr[4:0] = NV DZ OF
// UF NX). Floating-point exceptions never trap; they only set flags, which
// stay set until software clears them through a CSR instruction.
//
// fcsr only changes on a rising edge where the instruction in execute
// actually moves on to the memory stage (`i_advance`). An instruction can sit
// in execute for several cycles (for example while a cache miss freezes the
// pipeline); committing its flags or CSR write on every one of those cycles
// would make a CSR instruction read back its own write.
module fpu_shr64 (
    input  wire [63:0] x,
    input  wire [6:0]  sh,
    output reg  [63:0] y
);
    always @(*) begin
        case (sh)
            7'd0: y = x >> 0;
            7'd1: y = x >> 1;
            7'd2: y = x >> 2;
            7'd3: y = x >> 3;
            7'd4: y = x >> 4;
            7'd5: y = x >> 5;
            7'd6: y = x >> 6;
            7'd7: y = x >> 7;
            7'd8: y = x >> 8;
            7'd9: y = x >> 9;
            7'd10: y = x >> 10;
            7'd11: y = x >> 11;
            7'd12: y = x >> 12;
            7'd13: y = x >> 13;
            7'd14: y = x >> 14;
            7'd15: y = x >> 15;
            7'd16: y = x >> 16;
            7'd17: y = x >> 17;
            7'd18: y = x >> 18;
            7'd19: y = x >> 19;
            7'd20: y = x >> 20;
            7'd21: y = x >> 21;
            7'd22: y = x >> 22;
            7'd23: y = x >> 23;
            7'd24: y = x >> 24;
            7'd25: y = x >> 25;
            7'd26: y = x >> 26;
            7'd27: y = x >> 27;
            7'd28: y = x >> 28;
            7'd29: y = x >> 29;
            7'd30: y = x >> 30;
            7'd31: y = x >> 31;
            7'd32: y = x >> 32;
            7'd33: y = x >> 33;
            7'd34: y = x >> 34;
            7'd35: y = x >> 35;
            7'd36: y = x >> 36;
            7'd37: y = x >> 37;
            7'd38: y = x >> 38;
            7'd39: y = x >> 39;
            7'd40: y = x >> 40;
            7'd41: y = x >> 41;
            7'd42: y = x >> 42;
            7'd43: y = x >> 43;
            7'd44: y = x >> 44;
            7'd45: y = x >> 45;
            7'd46: y = x >> 46;
            7'd47: y = x >> 47;
            7'd48: y = x >> 48;
            7'd49: y = x >> 49;
            7'd50: y = x >> 50;
            7'd51: y = x >> 51;
            7'd52: y = x >> 52;
            7'd53: y = x >> 53;
            7'd54: y = x >> 54;
            7'd55: y = x >> 55;
            7'd56: y = x >> 56;
            7'd57: y = x >> 57;
            7'd58: y = x >> 58;
            7'd59: y = x >> 59;
            7'd60: y = x >> 60;
            7'd61: y = x >> 61;
            7'd62: y = x >> 62;
            7'd63: y = x >> 63;
            default: y = 64'b0;
        endcase
    end
endmodule

module fpu_shl64 (
    input  wire [63:0] x,
    input  wire [6:0]  sh,
    output reg  [63:0] y
);
    always @(*) begin
        case (sh)
            7'd0: y = x << 0;
            7'd1: y = x << 1;
            7'd2: y = x << 2;
            7'd3: y = x << 3;
            7'd4: y = x << 4;
            7'd5: y = x << 5;
            7'd6: y = x << 6;
            7'd7: y = x << 7;
            7'd8: y = x << 8;
            7'd9: y = x << 9;
            7'd10: y = x << 10;
            7'd11: y = x << 11;
            7'd12: y = x << 12;
            7'd13: y = x << 13;
            7'd14: y = x << 14;
            7'd15: y = x << 15;
            7'd16: y = x << 16;
            7'd17: y = x << 17;
            7'd18: y = x << 18;
            7'd19: y = x << 19;
            7'd20: y = x << 20;
            7'd21: y = x << 21;
            7'd22: y = x << 22;
            7'd23: y = x << 23;
            7'd24: y = x << 24;
            7'd25: y = x << 25;
            7'd26: y = x << 26;
            7'd27: y = x << 27;
            7'd28: y = x << 28;
            7'd29: y = x << 29;
            7'd30: y = x << 30;
            7'd31: y = x << 31;
            7'd32: y = x << 32;
            7'd33: y = x << 33;
            7'd34: y = x << 34;
            7'd35: y = x << 35;
            7'd36: y = x << 36;
            7'd37: y = x << 37;
            7'd38: y = x << 38;
            7'd39: y = x << 39;
            7'd40: y = x << 40;
            7'd41: y = x << 41;
            7'd42: y = x << 42;
            7'd43: y = x << 43;
            7'd44: y = x << 44;
            7'd45: y = x << 45;
            7'd46: y = x << 46;
            7'd47: y = x << 47;
            7'd48: y = x << 48;
            7'd49: y = x << 49;
            7'd50: y = x << 50;
            7'd51: y = x << 51;
            7'd52: y = x << 52;
            7'd53: y = x << 53;
            7'd54: y = x << 54;
            7'd55: y = x << 55;
            7'd56: y = x << 56;
            7'd57: y = x << 57;
            7'd58: y = x << 58;
            7'd59: y = x << 59;
            7'd60: y = x << 60;
            7'd61: y = x << 61;
            7'd62: y = x << 62;
            7'd63: y = x << 63;
            default: y = 64'b0;
        endcase
    end
endmodule

module fpu_shr_sticky64 (
    input wire [63:0] x,
    input wire [6:0] sh,
    output reg [63:0] y
);
    always @(*) begin
        case (sh)
            7'd0: y = x;
            7'd1: y = (x >> 1) | {63'b0, |x[0:0]};
            7'd2: y = (x >> 2) | {63'b0, |x[1:0]};
            7'd3: y = (x >> 3) | {63'b0, |x[2:0]};
            7'd4: y = (x >> 4) | {63'b0, |x[3:0]};
            7'd5: y = (x >> 5) | {63'b0, |x[4:0]};
            7'd6: y = (x >> 6) | {63'b0, |x[5:0]};
            7'd7: y = (x >> 7) | {63'b0, |x[6:0]};
            7'd8: y = (x >> 8) | {63'b0, |x[7:0]};
            7'd9: y = (x >> 9) | {63'b0, |x[8:0]};
            7'd10: y = (x >> 10) | {63'b0, |x[9:0]};
            7'd11: y = (x >> 11) | {63'b0, |x[10:0]};
            7'd12: y = (x >> 12) | {63'b0, |x[11:0]};
            7'd13: y = (x >> 13) | {63'b0, |x[12:0]};
            7'd14: y = (x >> 14) | {63'b0, |x[13:0]};
            7'd15: y = (x >> 15) | {63'b0, |x[14:0]};
            7'd16: y = (x >> 16) | {63'b0, |x[15:0]};
            7'd17: y = (x >> 17) | {63'b0, |x[16:0]};
            7'd18: y = (x >> 18) | {63'b0, |x[17:0]};
            7'd19: y = (x >> 19) | {63'b0, |x[18:0]};
            7'd20: y = (x >> 20) | {63'b0, |x[19:0]};
            7'd21: y = (x >> 21) | {63'b0, |x[20:0]};
            7'd22: y = (x >> 22) | {63'b0, |x[21:0]};
            7'd23: y = (x >> 23) | {63'b0, |x[22:0]};
            7'd24: y = (x >> 24) | {63'b0, |x[23:0]};
            7'd25: y = (x >> 25) | {63'b0, |x[24:0]};
            7'd26: y = (x >> 26) | {63'b0, |x[25:0]};
            7'd27: y = (x >> 27) | {63'b0, |x[26:0]};
            7'd28: y = (x >> 28) | {63'b0, |x[27:0]};
            7'd29: y = (x >> 29) | {63'b0, |x[28:0]};
            7'd30: y = (x >> 30) | {63'b0, |x[29:0]};
            7'd31: y = (x >> 31) | {63'b0, |x[30:0]};
            7'd32: y = (x >> 32) | {63'b0, |x[31:0]};
            7'd33: y = (x >> 33) | {63'b0, |x[32:0]};
            7'd34: y = (x >> 34) | {63'b0, |x[33:0]};
            7'd35: y = (x >> 35) | {63'b0, |x[34:0]};
            7'd36: y = (x >> 36) | {63'b0, |x[35:0]};
            7'd37: y = (x >> 37) | {63'b0, |x[36:0]};
            7'd38: y = (x >> 38) | {63'b0, |x[37:0]};
            7'd39: y = (x >> 39) | {63'b0, |x[38:0]};
            7'd40: y = (x >> 40) | {63'b0, |x[39:0]};
            7'd41: y = (x >> 41) | {63'b0, |x[40:0]};
            7'd42: y = (x >> 42) | {63'b0, |x[41:0]};
            7'd43: y = (x >> 43) | {63'b0, |x[42:0]};
            7'd44: y = (x >> 44) | {63'b0, |x[43:0]};
            7'd45: y = (x >> 45) | {63'b0, |x[44:0]};
            7'd46: y = (x >> 46) | {63'b0, |x[45:0]};
            7'd47: y = (x >> 47) | {63'b0, |x[46:0]};
            7'd48: y = (x >> 48) | {63'b0, |x[47:0]};
            7'd49: y = (x >> 49) | {63'b0, |x[48:0]};
            7'd50: y = (x >> 50) | {63'b0, |x[49:0]};
            7'd51: y = (x >> 51) | {63'b0, |x[50:0]};
            7'd52: y = (x >> 52) | {63'b0, |x[51:0]};
            7'd53: y = (x >> 53) | {63'b0, |x[52:0]};
            7'd54: y = (x >> 54) | {63'b0, |x[53:0]};
            7'd55: y = (x >> 55) | {63'b0, |x[54:0]};
            7'd56: y = (x >> 56) | {63'b0, |x[55:0]};
            7'd57: y = (x >> 57) | {63'b0, |x[56:0]};
            7'd58: y = (x >> 58) | {63'b0, |x[57:0]};
            7'd59: y = (x >> 59) | {63'b0, |x[58:0]};
            7'd60: y = (x >> 60) | {63'b0, |x[59:0]};
            7'd61: y = (x >> 61) | {63'b0, |x[60:0]};
            7'd62: y = (x >> 62) | {63'b0, |x[61:0]};
            7'd63: y = (x >> 63) | {63'b0, |x[62:0]};
            default: y = {63'b0, |x};
        endcase
    end
endmodule

module fpu_low_nonzero64 (
    input wire [63:0] x,
    input wire [6:0] sh,
    output reg y
);
    always @(*) begin
        case (sh)
            7'd0: y = 1'b0;
            7'd1: y = |x[0:0];
            7'd2: y = |x[1:0];
            7'd3: y = |x[2:0];
            7'd4: y = |x[3:0];
            7'd5: y = |x[4:0];
            7'd6: y = |x[5:0];
            7'd7: y = |x[6:0];
            7'd8: y = |x[7:0];
            7'd9: y = |x[8:0];
            7'd10: y = |x[9:0];
            7'd11: y = |x[10:0];
            7'd12: y = |x[11:0];
            7'd13: y = |x[12:0];
            7'd14: y = |x[13:0];
            7'd15: y = |x[14:0];
            7'd16: y = |x[15:0];
            7'd17: y = |x[16:0];
            7'd18: y = |x[17:0];
            7'd19: y = |x[18:0];
            7'd20: y = |x[19:0];
            7'd21: y = |x[20:0];
            7'd22: y = |x[21:0];
            7'd23: y = |x[22:0];
            7'd24: y = |x[23:0];
            7'd25: y = |x[24:0];
            7'd26: y = |x[25:0];
            7'd27: y = |x[26:0];
            7'd28: y = |x[27:0];
            7'd29: y = |x[28:0];
            7'd30: y = |x[29:0];
            7'd31: y = |x[30:0];
            7'd32: y = |x[31:0];
            7'd33: y = |x[32:0];
            7'd34: y = |x[33:0];
            7'd35: y = |x[34:0];
            7'd36: y = |x[35:0];
            7'd37: y = |x[36:0];
            7'd38: y = |x[37:0];
            7'd39: y = |x[38:0];
            7'd40: y = |x[39:0];
            7'd41: y = |x[40:0];
            7'd42: y = |x[41:0];
            7'd43: y = |x[42:0];
            7'd44: y = |x[43:0];
            7'd45: y = |x[44:0];
            7'd46: y = |x[45:0];
            7'd47: y = |x[46:0];
            7'd48: y = |x[47:0];
            7'd49: y = |x[48:0];
            7'd50: y = |x[49:0];
            7'd51: y = |x[50:0];
            7'd52: y = |x[51:0];
            7'd53: y = |x[52:0];
            7'd54: y = |x[53:0];
            7'd55: y = |x[54:0];
            7'd56: y = |x[55:0];
            7'd57: y = |x[56:0];
            7'd58: y = |x[57:0];
            7'd59: y = |x[58:0];
            7'd60: y = |x[59:0];
            7'd61: y = |x[60:0];
            7'd62: y = |x[61:0];
            7'd63: y = |x[62:0];
            default: y = |x;
        endcase
    end
endmodule

module fpu_guard64 (
    input wire [63:0] x,
    input wire [6:0] sh,
    output reg y
);
    always @(*) begin
        case (sh)
            7'd0: y = 1'b0;
            7'd1: y = x[0];
            7'd2: y = x[1];
            7'd3: y = x[2];
            7'd4: y = x[3];
            7'd5: y = x[4];
            7'd6: y = x[5];
            7'd7: y = x[6];
            7'd8: y = x[7];
            7'd9: y = x[8];
            7'd10: y = x[9];
            7'd11: y = x[10];
            7'd12: y = x[11];
            7'd13: y = x[12];
            7'd14: y = x[13];
            7'd15: y = x[14];
            7'd16: y = x[15];
            7'd17: y = x[16];
            7'd18: y = x[17];
            7'd19: y = x[18];
            7'd20: y = x[19];
            7'd21: y = x[20];
            7'd22: y = x[21];
            7'd23: y = x[22];
            7'd24: y = x[23];
            7'd25: y = x[24];
            7'd26: y = x[25];
            7'd27: y = x[26];
            7'd28: y = x[27];
            7'd29: y = x[28];
            7'd30: y = x[29];
            7'd31: y = x[30];
            7'd32: y = x[31];
            7'd33: y = x[32];
            7'd34: y = x[33];
            7'd35: y = x[34];
            7'd36: y = x[35];
            7'd37: y = x[36];
            7'd38: y = x[37];
            7'd39: y = x[38];
            7'd40: y = x[39];
            7'd41: y = x[40];
            7'd42: y = x[41];
            7'd43: y = x[42];
            7'd44: y = x[43];
            7'd45: y = x[44];
            7'd46: y = x[45];
            7'd47: y = x[46];
            7'd48: y = x[47];
            7'd49: y = x[48];
            7'd50: y = x[49];
            7'd51: y = x[50];
            7'd52: y = x[51];
            7'd53: y = x[52];
            7'd54: y = x[53];
            7'd55: y = x[54];
            7'd56: y = x[55];
            7'd57: y = x[56];
            7'd58: y = x[57];
            7'd59: y = x[58];
            7'd60: y = x[59];
            7'd61: y = x[60];
            7'd62: y = x[61];
            7'd63: y = x[62];
            7'd64: y = x[63];
            default: y = 1'b0;
        endcase
    end
endmodule

module fpu_lead64 (
    input wire [63:0] x,
    output reg [6:0] y
);
    always @(*) begin
        casez (x)
            64'b1???????????????????????????????????????????????????????????????: y = 7'd63;
            64'b01??????????????????????????????????????????????????????????????: y = 7'd62;
            64'b001?????????????????????????????????????????????????????????????: y = 7'd61;
            64'b0001????????????????????????????????????????????????????????????: y = 7'd60;
            64'b00001???????????????????????????????????????????????????????????: y = 7'd59;
            64'b000001??????????????????????????????????????????????????????????: y = 7'd58;
            64'b0000001?????????????????????????????????????????????????????????: y = 7'd57;
            64'b00000001????????????????????????????????????????????????????????: y = 7'd56;
            64'b000000001???????????????????????????????????????????????????????: y = 7'd55;
            64'b0000000001??????????????????????????????????????????????????????: y = 7'd54;
            64'b00000000001?????????????????????????????????????????????????????: y = 7'd53;
            64'b000000000001????????????????????????????????????????????????????: y = 7'd52;
            64'b0000000000001???????????????????????????????????????????????????: y = 7'd51;
            64'b00000000000001??????????????????????????????????????????????????: y = 7'd50;
            64'b000000000000001?????????????????????????????????????????????????: y = 7'd49;
            64'b0000000000000001????????????????????????????????????????????????: y = 7'd48;
            64'b00000000000000001???????????????????????????????????????????????: y = 7'd47;
            64'b000000000000000001??????????????????????????????????????????????: y = 7'd46;
            64'b0000000000000000001?????????????????????????????????????????????: y = 7'd45;
            64'b00000000000000000001????????????????????????????????????????????: y = 7'd44;
            64'b000000000000000000001???????????????????????????????????????????: y = 7'd43;
            64'b0000000000000000000001??????????????????????????????????????????: y = 7'd42;
            64'b00000000000000000000001?????????????????????????????????????????: y = 7'd41;
            64'b000000000000000000000001????????????????????????????????????????: y = 7'd40;
            64'b0000000000000000000000001???????????????????????????????????????: y = 7'd39;
            64'b00000000000000000000000001??????????????????????????????????????: y = 7'd38;
            64'b000000000000000000000000001?????????????????????????????????????: y = 7'd37;
            64'b0000000000000000000000000001????????????????????????????????????: y = 7'd36;
            64'b00000000000000000000000000001???????????????????????????????????: y = 7'd35;
            64'b000000000000000000000000000001??????????????????????????????????: y = 7'd34;
            64'b0000000000000000000000000000001?????????????????????????????????: y = 7'd33;
            64'b00000000000000000000000000000001????????????????????????????????: y = 7'd32;
            64'b000000000000000000000000000000001???????????????????????????????: y = 7'd31;
            64'b0000000000000000000000000000000001??????????????????????????????: y = 7'd30;
            64'b00000000000000000000000000000000001?????????????????????????????: y = 7'd29;
            64'b000000000000000000000000000000000001????????????????????????????: y = 7'd28;
            64'b0000000000000000000000000000000000001???????????????????????????: y = 7'd27;
            64'b00000000000000000000000000000000000001??????????????????????????: y = 7'd26;
            64'b000000000000000000000000000000000000001?????????????????????????: y = 7'd25;
            64'b0000000000000000000000000000000000000001????????????????????????: y = 7'd24;
            64'b00000000000000000000000000000000000000001???????????????????????: y = 7'd23;
            64'b000000000000000000000000000000000000000001??????????????????????: y = 7'd22;
            64'b0000000000000000000000000000000000000000001?????????????????????: y = 7'd21;
            64'b00000000000000000000000000000000000000000001????????????????????: y = 7'd20;
            64'b000000000000000000000000000000000000000000001???????????????????: y = 7'd19;
            64'b0000000000000000000000000000000000000000000001??????????????????: y = 7'd18;
            64'b00000000000000000000000000000000000000000000001?????????????????: y = 7'd17;
            64'b000000000000000000000000000000000000000000000001????????????????: y = 7'd16;
            64'b0000000000000000000000000000000000000000000000001???????????????: y = 7'd15;
            64'b00000000000000000000000000000000000000000000000001??????????????: y = 7'd14;
            64'b000000000000000000000000000000000000000000000000001?????????????: y = 7'd13;
            64'b0000000000000000000000000000000000000000000000000001????????????: y = 7'd12;
            64'b00000000000000000000000000000000000000000000000000001???????????: y = 7'd11;
            64'b000000000000000000000000000000000000000000000000000001??????????: y = 7'd10;
            64'b0000000000000000000000000000000000000000000000000000001?????????: y = 7'd9;
            64'b00000000000000000000000000000000000000000000000000000001????????: y = 7'd8;
            64'b000000000000000000000000000000000000000000000000000000001???????: y = 7'd7;
            64'b0000000000000000000000000000000000000000000000000000000001??????: y = 7'd6;
            64'b00000000000000000000000000000000000000000000000000000000001?????: y = 7'd5;
            64'b000000000000000000000000000000000000000000000000000000000001????: y = 7'd4;
            64'b0000000000000000000000000000000000000000000000000000000000001???: y = 7'd3;
            64'b00000000000000000000000000000000000000000000000000000000000001??: y = 7'd2;
            64'b000000000000000000000000000000000000000000000000000000000000001?: y = 7'd1;
            64'b0000000000000000000000000000000000000000000000000000000000000001: y = 7'd0;
            default: y = 7'd64;
        endcase
    end
endmodule

module fpu_pack_round (
    input  wire               sign,
    input  wire signed [11:0] exp_in,
    input  wire [63:0]        sig_in,
    input  wire [2:0]         rm,
    output reg  [36:0]        y
);
    reg [6:0] den_amt;
    reg signed [11:0] den_amt_s;
    wire [63:0] sig_shifted;
    reg [63:0] sig_work;
    reg signed [11:0] exp_work;
    reg [23:0] kept;
    reg guard_bit;
    reg sticky_bit;
    reg inexact;
    reg increment;
    reg [24:0] rounded;
    reg [23:0] kept2;
    reg signed [11:0] exp2;
    reg [7:0] exp_field;
    reg overflow;
    reg to_inf;
    reg underflow;
    reg [31:0] result_bits;

    always @(*) begin
        den_amt_s = 12'sd1 - exp_in;
        den_amt = (exp_in < -12'sd62) ? 7'd64 :
                  (exp_in < 12'sd1) ? den_amt_s[6:0] : 7'd0;
    end

    fpu_shr_sticky64 u_den_shift (.x(sig_in), .sh(den_amt), .y(sig_shifted));

    always @(*) begin
        sig_work = (exp_in < 12'sd1) ? sig_shifted : sig_in;
        exp_work = (exp_in < 12'sd1) ? 12'sd1 : exp_in;
        kept = sig_work[55:32];
        guard_bit = sig_work[31];
        sticky_bit = |sig_work[30:0];
        inexact = guard_bit | sticky_bit;
        case (rm)
            3'b000: increment = guard_bit & (sticky_bit | kept[0]);
            3'b001: increment = 1'b0;
            3'b010: increment = sign & inexact;
            3'b011: increment = (~sign) & inexact;
            3'b100: increment = guard_bit;
            default: increment = 1'b0;
        endcase
        rounded = {1'b0, kept} + {24'b0, increment};
        kept2 = rounded[24] ? rounded[24:1] : rounded[23:0];
        exp2 = rounded[24] ? (exp_work + 12'sd1) : exp_work;
        overflow = (exp2 >= 12'sd255);
        exp_field = ((exp2 == 12'sd1) && !kept2[23]) ? 8'd0 : exp2[7:0];
        underflow = inexact && !overflow && (exp_field == 8'd0);
        case (rm)
            3'b000: to_inf = 1'b1;
            3'b001: to_inf = 1'b0;
            3'b010: to_inf = sign;
            3'b011: to_inf = ~sign;
            3'b100: to_inf = 1'b1;
            default: to_inf = 1'b1;
        endcase
        result_bits = overflow ?
                      (to_inf ? {sign, 8'hFF, 23'b0} : {sign, 8'hFE, 23'h7FFFFF}) :
                      {sign, exp_field, kept2[22:0]};
        y = (sig_in == 64'b0) ? {5'b0, sign, 31'b0} :
            {{2'b0, overflow, underflow, (overflow | inexact)}, result_bits};
    end
endmodule

module fpu (
    // Global clock.
    input  wire        i_clk,
    // Synchronous active-high reset. Clears fcsr (frm = round to nearest,
    // ties to even; no flags set).
    input  wire        i_rst,
    // The instruction word in the execute stage.
    input  wire [31:0] i_inst,
    // Asserted when `i_inst` is a valid, legal floating-point unit
    // instruction (decoder `o_fpu`): every OP-FP and fused multiply-add
    // instruction and the CSR instructions on fflags/frm/fcsr.
    input  wire        i_valid,
    // Asserted when the instruction in execute advances to the memory stage
    // on the next rising edge. Side effects (fcsr updates) happen only then.
    input  wire        i_advance,
    // Floating-point source operands (rs1, rs2, rs3), raw IEEE bit patterns.
    input  wire [31:0] i_frs1,
    input  wire [31:0] i_frs2,
    input  wire [31:0] i_frs3,
    // Integer source operand (forwarded rs1), used by fmv.w.x, fcvt.s.w[u]
    // and the register forms of the CSR instructions.
    input  wire [31:0] i_xrs1,
    // Result for instructions that write a floating-point register.
    output wire [31:0] o_fp_result,
    // Result for instructions that write an integer register: fmv.x.w,
    // fclass.s, feq/flt/fle.s, fcvt.w[u].s, and the old CSR value.
    output wire [31:0] o_int_result,
    // The accrued exception flags as they will be after this instruction
    // (reported in the retire trace).
    output wire [ 4:0] o_fflags,
    // Asserted while a multi-cycle operation (fdiv.s/fsqrt.s) is in
    // progress and the instruction must stay in execute.
    output wire        o_busy,
    // Asserted when a rounding instruction selects the dynamic rounding mode
    // (rm = 111) while frm holds a reserved value (101-111). The instruction
    // traps as illegal and changes no state.
    output wire        o_rm_trap
);

    localparam [31:0] CANON_NAN = 32'h7FC00000;

    // Decode the instruction fields used by the FPU.   
    wire [6:0] opcode = i_inst[6:0];
    wire [2:0] funct3 = i_inst[14:12];
    wire [4:0] rs1f = i_inst[19:15];
    wire [4:0] rs2f = i_inst[24:20];
    wire [6:0] funct7 = i_inst[31:25];
    wire [11:0] csr_addr = i_inst[31:20];

    localparam [6:0] OPC_OP_FP = 7'b1010011;
    localparam [6:0] OPC_MADD  = 7'b1000011;
    localparam [6:0] OPC_MSUB  = 7'b1000111;
    localparam [6:0] OPC_NMSUB = 7'b1001011;
    localparam [6:0] OPC_NMADD = 7'b1001111;
    localparam [6:0] OPC_SYSTEM= 7'b1110011;

    // Store the rounding mode and accrued floating-point exception flags.
    reg [7:0] fcsr;
    wire [2:0] frm = fcsr[7:5];
    wire [4:0] old_fflags = fcsr[4:0];

    // Identify each supported floating-point and CSR instruction class
    wire is_fused = (opcode == OPC_MADD) | (opcode == OPC_MSUB) |
                    (opcode == OPC_NMSUB) | (opcode == OPC_NMADD);
    wire is_csr = (opcode == OPC_SYSTEM) && (funct3 != 3'b000) && (funct3 != 3'b100);
    wire is_opfp = (opcode == OPC_OP_FP);

    wire is_add = is_opfp && (funct7 == 7'b0000000);
    wire is_sub = is_opfp && (funct7 == 7'b0000100);
    wire is_mul = is_opfp && (funct7 == 7'b0001000);
    wire is_div = is_opfp && (funct7 == 7'b0001100);
    wire is_sqrt = is_opfp && (funct7 == 7'b0101100);
    wire is_sign = is_opfp && (funct7 == 7'b0010000);
    wire is_minmax = is_opfp && (funct7 == 7'b0010100);
    wire is_cmp = is_opfp && (funct7 == 7'b1010000);
    wire is_cvt_to_int = is_opfp && (funct7 == 7'b1100000);
    wire is_cvt_to_fp = is_opfp && (funct7 == 7'b1101000);
    wire is_fmv_x_w = is_opfp && (funct7 == 7'b1110000) && (funct3 == 3'b000);
    wire is_fclass = is_opfp && (funct7 == 7'b1110000) && (funct3 == 3'b001);
    wire is_fmv_w_x = is_opfp && (funct7 == 7'b1111000) && (funct3 == 3'b000);

    // Select the effective rounding mode and detect invalid dynamic rounding.
    wire needs_rm = is_add | is_sub | is_mul | is_div | is_sqrt |
                    is_cvt_to_int | is_cvt_to_fp | is_fused;
    wire [2:0] rm_eff = (funct3 == 3'b111) ? frm : funct3;
    assign o_rm_trap = i_valid && needs_rm && (funct3 == 3'b111) &&
                       ((frm == 3'b101) || (frm == 3'b110) || (frm == 3'b111));
    assign o_busy = 1'b0;

    // Unpack and classify the three floating-point source operands.
    wire a_sign = i_frs1[31];
    wire b_sign = i_frs2[31];
    wire c_sign = i_frs3[31];
    wire [7:0] a_exp = i_frs1[30:23];
    wire [7:0] b_exp = i_frs2[30:23];
    wire [7:0] c_exp = i_frs3[30:23];
    wire [22:0] a_frac = i_frs1[22:0];
    wire [22:0] b_frac = i_frs2[22:0];
    wire [22:0] c_frac = i_frs3[22:0];

    wire a_zero = (a_exp == 8'd0) && (a_frac == 23'd0);
    wire b_zero = (b_exp == 8'd0) && (b_frac == 23'd0);
    wire c_zero = (c_exp == 8'd0) && (c_frac == 23'd0);
    wire a_inf = (a_exp == 8'hFF) && (a_frac == 23'd0);
    wire b_inf = (b_exp == 8'hFF) && (b_frac == 23'd0);
    wire c_inf = (c_exp == 8'hFF) && (c_frac == 23'd0);
    wire a_nan = (a_exp == 8'hFF) && (a_frac != 23'd0);
    wire b_nan = (b_exp == 8'hFF) && (b_frac != 23'd0);
    wire c_nan = (c_exp == 8'hFF) && (c_frac != 23'd0);
    wire a_snan = a_nan && !a_frac[22];
    wire b_snan = b_nan && !b_frac[22];
    wire c_snan = c_nan && !c_frac[22];

    wire [7:0] a_eff = (a_exp == 8'd0) ? 8'd1 : a_exp;
    wire [7:0] b_eff = (b_exp == 8'd0) ? 8'd1 : b_exp;
    wire [7:0] c_eff = (c_exp == 8'd0) ? 8'd1 : c_exp;
    wire [23:0] a_sig = {(a_exp != 8'd0), a_frac};
    wire [23:0] b_sig = {(b_exp != 8'd0), b_frac};
    wire [23:0] c_sig = {(c_exp != 8'd0), c_frac};

    // Floating add/subtract finite datapath.
    wire b_add_sign = b_sign ^ is_sub;
    wire [63:0] a_add_ext = {8'b0, a_sig, 32'b0};
    wire [63:0] b_add_ext = {8'b0, b_sig, 32'b0};
    wire [7:0] add_exp_max = (a_eff >= b_eff) ? a_eff : b_eff;
    wire [8:0] add_da9 = {1'b0, add_exp_max} - {1'b0, a_eff};
    wire [8:0] add_db9 = {1'b0, add_exp_max} - {1'b0, b_eff};
    wire [6:0] add_da = (add_da9 > 9'd63) ? 7'd64 : add_da9[6:0];
    wire [6:0] add_db = (add_db9 > 9'd63) ? 7'd64 : add_db9[6:0];
    wire [63:0] a_add_al;
    wire [63:0] b_add_al;
    fpu_shr_sticky64 u_add_shift_a (.x(a_add_ext), .sh(add_da), .y(a_add_al));
    fpu_shr_sticky64 u_add_shift_b (.x(b_add_ext), .sh(add_db), .y(b_add_al));
    wire add_same_sign = (a_sign == b_add_sign);
    wire add_a_ge_b = (a_add_al >= b_add_al);
    wire [63:0] add_mag = add_same_sign ? (a_add_al + b_add_al) :
                          (add_a_ge_b ? (a_add_al - b_add_al) : (b_add_al - a_add_al));
    wire add_sign_res0 = add_same_sign ? a_sign : (add_a_ge_b ? a_sign : b_add_sign);
    wire [6:0] add_lead;
    fpu_lead64 u_add_lead (.x(add_mag), .y(add_lead));
    wire [6:0] add_need_left = (add_lead >= 7'd55) ? 7'd0 : (7'd55 - add_lead);
    wire [7:0] add_max_left8 = (add_exp_max > 8'd1) ? (add_exp_max - 8'd1) : 8'd0;
    wire [6:0] add_left = ({1'b0, add_need_left} > add_max_left8) ? add_max_left8[6:0] : add_need_left;
    wire add_carry = add_mag[56];
    wire [63:0] add_norm_r;
    wire [63:0] add_norm_l;
    wire [63:0] add_norm = add_carry ? add_norm_r : add_norm_l;
    fpu_shr_sticky64 u_add_norm_r (.x(add_mag), .sh(7'd1), .y(add_norm_r));
    fpu_shl64 u_add_norm_l (.x(add_mag), .sh(add_left), .y(add_norm_l));
    reg signed [11:0] add_exp_s;
    reg signed [11:0] add_left_s;
    always @(*) begin
        add_exp_s[11:8] = 4'b0;
        add_exp_s[7:0] = add_exp_max;
        add_left_s[11:7] = 5'b0;
        add_left_s[6:0] = add_left;
    end
    wire signed [11:0] add_exp_norm = add_carry ? (add_exp_s + 12'sd1) :
                                             (add_exp_s - add_left_s);
    wire add_zero_sign = add_same_sign ? a_sign : (rm_eff == 3'b010);
    wire [36:0] add_pack0;
    fpu_pack_round u_add_pack (.sign(add_sign_res0), .exp_in(add_exp_norm), .sig_in(add_norm), .rm(rm_eff), .y(add_pack0));
    wire [36:0] add_pack = (add_mag == 64'b0) ? {5'b0, add_zero_sign, 31'b0} : add_pack0;
    wire add_any_nan = a_nan | b_nan;
    wire add_inf_invalid = a_inf && b_inf && (a_sign != b_add_sign);
    wire [31:0] add_bits = add_any_nan ? CANON_NAN :
                           add_inf_invalid ? CANON_NAN :
                           a_inf ? {a_sign, 8'hFF, 23'b0} :
                           b_inf ? {b_add_sign, 8'hFF, 23'b0} : add_pack[31:0];
    wire [4:0] add_flags = (add_any_nan || add_inf_invalid) ?
                           {(a_snan | b_snan | add_inf_invalid), 4'b0000} :
                           (a_inf || b_inf) ? 5'b00000 :
                           add_pack[36:32];

    // Build a 24x24 significand multiplier from partial products.
    wire [63:0] fp_mul_pp [0:23];
    wire [63:0] fp_mul_sum [0:24];
    assign fp_mul_sum[0] = 64'b0;
    genvar fmi;
    generate
        for (fmi = 0; fmi < 24; fmi = fmi + 1) begin : fp_mul_rows
            assign fp_mul_pp[fmi] = b_sig[fmi]
                                   ? {{(40-fmi){1'b0}}, a_sig, {fmi{1'b0}}}
                                   : 64'b0;
            assign fp_mul_sum[fmi+1] = fp_mul_sum[fmi] + fp_mul_pp[fmi];
        end
    endgenerate
    wire [47:0] fp_product48 = fp_mul_sum[24][47:0];
    wire [63:0] fp_product64 = {16'b0, fp_product48};
    wire [6:0] fp_prod_lead;
    fpu_lead64 u_prod_lead (.x(fp_product64), .y(fp_prod_lead));
    wire [6:0] fp_prod_left = (fp_prod_lead == 7'd64) ? 7'd0 : (7'd55 - fp_prod_lead);
    wire [63:0] fp_prod_norm;
    fpu_shl64 u_prod_norm (.x(fp_product64), .sh(fp_prod_left), .y(fp_prod_norm));
    reg signed [11:0] aeff_s;
    reg signed [11:0] beff_s;
    reg signed [11:0] fp_prod_lead_s;
    always @(*) begin
        aeff_s[11:8] = 4'b0;
        aeff_s[7:0] = a_eff;
        beff_s[11:8] = 4'b0;
        beff_s[7:0] = b_eff;
        fp_prod_lead_s[11:7] = 5'b0;
        fp_prod_lead_s[6:0] = fp_prod_lead;
    end
    wire signed [11:0] prod_lead_delta = fp_prod_lead_s - 12'sd46;
    wire signed [11:0] fp_prod_exp = aeff_s + beff_s - 12'sd127 + prod_lead_delta;
    wire fp_prod_sign = a_sign ^ b_sign;
    wire [36:0] mul_pack;
    fpu_pack_round u_mul_pack (.sign(fp_prod_sign), .exp_in(fp_prod_exp), .sig_in(fp_prod_norm), .rm(rm_eff), .y(mul_pack));
    wire mul_invalid = (a_inf && b_zero) || (b_inf && a_zero);
    wire mul_any_nan = a_nan | b_nan;
    wire [31:0] mul_bits = mul_any_nan ? CANON_NAN :
                           mul_invalid ? CANON_NAN :
                           (a_inf || b_inf) ? {fp_prod_sign, 8'hFF, 23'b0} :
                           (a_zero || b_zero) ? {fp_prod_sign, 31'b0} : mul_pack[31:0];
    wire [4:0] mul_flags = (mul_any_nan || mul_invalid) ?
                           {(a_snan | b_snan | mul_invalid), 4'b0000} :
                           (a_inf || b_inf || a_zero || b_zero) ? 5'b00000 :
                           mul_pack[36:32];

    // Normalize significands before divide and square-root operations.
    wire [6:0] a_sig_lead;
    wire [6:0] b_sig_lead;
    fpu_lead64 u_a_sig_lead (.x({40'b0, a_sig}), .y(a_sig_lead));
    fpu_lead64 u_b_sig_lead (.x({40'b0, b_sig}), .y(b_sig_lead));
    wire [6:0] a_norm_left = a_zero ? 7'd0 : (7'd23 - a_sig_lead);
    wire [6:0] b_norm_left = b_zero ? 7'd0 : (7'd23 - b_sig_lead);
    wire [63:0] a_sig_norm64;
    wire [63:0] b_sig_norm64;
    fpu_shl64 u_a_sig_norm (.x({40'b0, a_sig}), .sh(a_norm_left), .y(a_sig_norm64));
    fpu_shl64 u_b_sig_norm (.x({40'b0, b_sig}), .sh(b_norm_left), .y(b_sig_norm64));
    wire [23:0] a_sig_norm = a_sig_norm64[23:0];
    wire [23:0] b_sig_norm = b_sig_norm64[23:0];
    reg signed [11:0] a_norm_left_s;
    reg signed [11:0] b_norm_left_s;
    always @(*) begin
        a_norm_left_s[11:7] = 5'b0;
        a_norm_left_s[6:0] = a_norm_left;
        b_norm_left_s[11:7] = 5'b0;
        b_norm_left_s[6:0] = b_norm_left;
    end
    wire signed [11:0] a_exp_norm_s = aeff_s - a_norm_left_s;
    wire signed [11:0] b_exp_norm_s = beff_s - b_norm_left_s;

    // Perform restoring floating-point division and round the quotient.
    wire [49:0] fp_div_num = {a_sig_norm, 26'b0};
    wire [24:0] fp_div_rem [0:50];
    wire [49:0] fp_div_q;
    wire [24:0] fp_div_trial [0:49];
    wire [49:0] fp_div_take;
    assign fp_div_rem[0] = 25'b0;
    genvar fdi;
    generate
        for (fdi = 0; fdi < 50; fdi = fdi + 1) begin : fp_div_steps
            assign fp_div_trial[fdi] = {fp_div_rem[fdi][23:0], fp_div_num[49-fdi]};
            assign fp_div_take[49-fdi] = (fp_div_trial[fdi] >= {1'b0, b_sig_norm});
            assign fp_div_rem[fdi+1] = fp_div_take[49-fdi]
                                     ? (fp_div_trial[fdi] - {1'b0, b_sig_norm})
                                     : fp_div_trial[fdi];
            assign fp_div_q[49-fdi] = fp_div_take[49-fdi];
        end
    endgenerate
    wire [26:0] fp_div_q27 = fp_div_q[26:0];
    wire [63:0] fp_div_sig_raw = {8'b0, fp_div_q27, 29'b0} |
                                  {63'b0, |fp_div_rem[50]};
    wire fp_div_need_norm = ~fp_div_q27[26];
    wire [63:0] fp_div_sig_shift;
    wire [63:0] fp_div_sig = fp_div_need_norm ? fp_div_sig_shift : fp_div_sig_raw;
    fpu_shl64 u_div_norm (.x(fp_div_sig_raw), .sh(7'd1), .y(fp_div_sig_shift));
    wire signed [11:0] fp_div_exp0 = a_exp_norm_s - b_exp_norm_s + 12'sd127;
    wire signed [11:0] fp_div_exp = fp_div_need_norm ? (fp_div_exp0 - 12'sd1) : fp_div_exp0;
    wire div_sign = a_sign ^ b_sign;
    wire [36:0] div_pack;
    fpu_pack_round u_div_pack (.sign(div_sign), .exp_in(fp_div_exp), .sig_in(fp_div_sig), .rm(rm_eff), .y(div_pack));
    wire div_invalid = (a_zero && b_zero) || (a_inf && b_inf);
    wire div_any_nan = a_nan | b_nan;
    wire div_by_zero = !a_zero && !a_inf && b_zero;
    wire [31:0] div_bits = div_any_nan ? CANON_NAN :
                           div_invalid ? CANON_NAN :
                           div_by_zero ? {div_sign, 8'hFF, 23'b0} :
                           a_inf ? {div_sign, 8'hFF, 23'b0} :
                           b_inf ? {div_sign, 31'b0} :
                           a_zero ? {div_sign, 31'b0} : div_pack[31:0];
    wire [4:0] div_flags = div_any_nan ? {a_snan | b_snan, 4'b0000} :
                           div_invalid ? 5'b10000 :
                           div_by_zero ? 5'b01000 :
                           (a_inf || b_inf || a_zero) ? 5'b00000 :
                           div_pack[36:32];

    // Compute floating-point square root with a bit-by-bit restoring algorithm.
    wire signed [11:0] sqrt_unbiased = a_exp_norm_s - 12'sd127;
    wire sqrt_odd = sqrt_unbiased[0];
    wire signed [11:0] sqrt_even_exp = sqrt_odd ? (sqrt_unbiased - 12'sd1) : sqrt_unbiased;
    wire signed [11:0] sqrt_out_exp = (sqrt_even_exp >>> 1) + 12'sd127;
    wire [51:0] sqrt_rad = sqrt_odd ? {a_sig_norm, 28'b0} : {1'b0, a_sig_norm, 27'b0};
    wire [53:0] sqrt_rem [0:26];
    wire [25:0] sqrt_root [0:26];
    wire [53:0] sqrt_trial [0:25];
    wire [53:0] sqrt_candidate [0:25];
    wire [25:0] sqrt_take;
    assign sqrt_rem[0] = 54'b0;
    assign sqrt_root[0] = 26'b0;
    genvar sqi;
    generate
        for (sqi = 0; sqi < 26; sqi = sqi + 1) begin : fp_sqrt_steps
            assign sqrt_trial[sqi] = {sqrt_rem[sqi][51:0], sqrt_rad[51-(2*sqi)], sqrt_rad[50-(2*sqi)]};
            assign sqrt_candidate[sqi] = {26'b0, sqrt_root[sqi], 2'b01};
            assign sqrt_take[25-sqi] = (sqrt_trial[sqi] >= sqrt_candidate[sqi]);
            assign sqrt_rem[sqi+1] = sqrt_take[25-sqi]
                                    ? (sqrt_trial[sqi] - sqrt_candidate[sqi])
                                    : sqrt_trial[sqi];
            assign sqrt_root[sqi+1] = {sqrt_root[sqi][24:0], sqrt_take[25-sqi]};
        end
    endgenerate
    wire [63:0] sqrt_sig = {8'b0, sqrt_root[26], 30'b0} |
                            {63'b0, |sqrt_rem[26]};
    wire [36:0] sqrt_pack;
    fpu_pack_round u_sqrt_pack (.sign(1'b0), .exp_in(sqrt_out_exp), .sig_in(sqrt_sig), .rm(rm_eff), .y(sqrt_pack));
    wire sqrt_invalid = a_sign && !a_zero;
    wire [31:0] sqrt_bits = a_nan ? CANON_NAN :
                            sqrt_invalid ? CANON_NAN :
                            a_inf ? 32'h7F800000 :
                            a_zero ? i_frs1 : sqrt_pack[31:0];
    wire [4:0] sqrt_flags = a_nan ? {a_snan, 4'b0000} :
                            sqrt_invalid ? 5'b10000 : sqrt_pack[36:32];

    // Compute fused multiply-add/subtract operations with one final rounding step.
    wire prod_negate = (opcode == OPC_NMSUB) || (opcode == OPC_NMADD);
    wire c_negate = (opcode == OPC_MSUB) || (opcode == OPC_NMADD);
    wire fma_prod_sign = fp_prod_sign ^ prod_negate;
    wire fma_c_sign = c_sign ^ c_negate;
    wire [63:0] c_ext = {8'b0, c_sig, 32'b0};
    reg signed [11:0] ceff_s;
    always @(*) begin
        ceff_s[11:8] = 4'b0;
        ceff_s[7:0] = c_eff;
    end
    wire signed [11:0] fma_prod_exp_nz = fp_prod_exp;
    wire signed [11:0] fma_prod_exp_use = (a_zero || b_zero) ? 12'sd1 : fma_prod_exp_nz;
    wire [63:0] fma_prod_sig_use = (a_zero || b_zero) ? 64'b0 : fp_prod_norm;
    wire signed [11:0] fma_exp_max_s = (fma_prod_exp_use >= ceff_s) ? fma_prod_exp_use : ceff_s;
    wire signed [11:0] fma_dp_s = fma_exp_max_s - fma_prod_exp_use;
    wire signed [11:0] fma_dc_s = fma_exp_max_s - ceff_s;
    wire [6:0] fma_dp = (fma_dp_s > 12'sd63) ? 7'd64 : fma_dp_s[6:0];
    wire [6:0] fma_dc = (fma_dc_s > 12'sd63) ? 7'd64 : fma_dc_s[6:0];
    wire [63:0] fma_p_al;
    wire [63:0] fma_c_al;
    fpu_shr_sticky64 u_fma_shift_p (.x(fma_prod_sig_use), .sh(fma_dp), .y(fma_p_al));
    fpu_shr_sticky64 u_fma_shift_c (.x(c_ext), .sh(fma_dc), .y(fma_c_al));
    wire fma_same_sign = (fma_prod_sign == fma_c_sign);
    wire fma_p_ge_c = (fma_p_al >= fma_c_al);
    wire [63:0] fma_mag = fma_same_sign ? (fma_p_al + fma_c_al) :
                          (fma_p_ge_c ? (fma_p_al - fma_c_al) : (fma_c_al - fma_p_al));
    wire fma_sign0 = fma_same_sign ? fma_prod_sign : (fma_p_ge_c ? fma_prod_sign : fma_c_sign);
    wire [6:0] fma_lead;
    fpu_lead64 u_fma_lead (.x(fma_mag), .y(fma_lead));
    wire [6:0] fma_need_left = (fma_lead >= 7'd55) ? 7'd0 : (7'd55 - fma_lead);
    wire signed [11:0] fma_max_left_s = (fma_exp_max_s > 12'sd1) ? (fma_exp_max_s - 12'sd1) : 12'sd0;
    reg signed [11:0] fma_need_left_s;
    always @(*) begin
        fma_need_left_s[11:7] = 5'b0;
        fma_need_left_s[6:0] = fma_need_left;
    end
    wire [6:0] fma_left = (fma_need_left_s > fma_max_left_s) ? fma_max_left_s[6:0] : fma_need_left;
    reg signed [11:0] fma_left_s;
    always @(*) begin
        fma_left_s[11:7] = 5'b0;
        fma_left_s[6:0] = fma_left;
    end
    wire fma_carry = fma_mag[56];
    wire [63:0] fma_norm_r;
    wire [63:0] fma_norm_l;
    wire [63:0] fma_norm = fma_carry ? fma_norm_r : fma_norm_l;
    fpu_shr_sticky64 u_fma_norm_r (.x(fma_mag), .sh(7'd1), .y(fma_norm_r));
    fpu_shl64 u_fma_norm_l (.x(fma_mag), .sh(fma_left), .y(fma_norm_l));
    wire signed [11:0] fma_exp_norm = fma_carry ? (fma_exp_max_s + 12'sd1) :
                                             (fma_exp_max_s - fma_left_s);
    wire fma_zero_sign = fma_same_sign ? fma_prod_sign : (rm_eff == 3'b010);
    wire [36:0] fma_pack0;
    fpu_pack_round u_fma_pack (.sign(fma_sign0), .exp_in(fma_exp_norm), .sig_in(fma_norm), .rm(rm_eff), .y(fma_pack0));
    wire [36:0] fma_pack = (fma_mag == 64'b0) ? {5'b0, fma_zero_sign, 31'b0} : fma_pack0;
    wire fma_mul_invalid = (a_inf && b_zero) || (b_inf && a_zero);
    wire fma_prod_inf = (a_inf || b_inf) && !fma_mul_invalid && !a_nan && !b_nan;
    wire fma_inf_cancel = fma_prod_inf && c_inf && (fma_prod_sign != fma_c_sign);
    wire fma_any_nan = a_nan || b_nan || c_nan;
    wire [31:0] fma_bits = (fma_any_nan || fma_mul_invalid || fma_inf_cancel) ? CANON_NAN :
                           fma_prod_inf ? {fma_prod_sign, 8'hFF, 23'b0} :
                           c_inf ? {fma_c_sign, 8'hFF, 23'b0} : fma_pack[31:0];
    wire [4:0] fma_flags = (fma_any_nan || fma_mul_invalid || fma_inf_cancel) ?
                           {(a_snan | b_snan | c_snan | fma_mul_invalid | fma_inf_cancel), 4'b0000} :
                           (fma_prod_inf || c_inf) ? 5'b00000 :
                           fma_pack[36:32];

    // Implement floating-point sign-injection operations.
    wire [31:0] sign_bits = (funct3 == 3'b000) ? {b_sign, i_frs1[30:0]} :
                            (funct3 == 3'b001) ? {~b_sign, i_frs1[30:0]} :
                                                {a_sign ^ b_sign, i_frs1[30:0]};

    // Implement floating-point comparisons, min/max, and classification.
    wire fp_both_zero = a_zero && b_zero;
    wire fp_equal = fp_both_zero ? 1'b1 : (i_frs1 == i_frs2);
    wire mag_less = (i_frs1[30:0] < i_frs2[30:0]);
    wire fp_less = fp_both_zero ? 1'b0 :
                   (a_sign != b_sign) ? a_sign :
                   a_sign ? (i_frs1[30:0] > i_frs2[30:0]) : mag_less;
    wire fp_le = fp_less | fp_equal;
    wire cmp_nan = a_nan | b_nan;
    wire cmp_value = (funct3 == 3'b010) ? fp_equal :
                     (funct3 == 3'b001) ? fp_less : fp_le;
    wire [31:0] cmp_int = {31'b0, cmp_nan ? 1'b0 : cmp_value};
    wire cmp_nv = (funct3 == 3'b010) ? (a_snan | b_snan) : cmp_nan;

    wire choose_a_min = fp_both_zero ? a_sign : fp_less;
    wire choose_a_max = fp_both_zero ? ~a_sign : (!fp_less && !fp_equal ? 1'b0 : fp_equal);
    wire [31:0] minmax_normal = (funct3 == 3'b000) ?
                                (choose_a_min ? i_frs1 : i_frs2) :
                                (fp_both_zero ? (a_sign ? i_frs2 : i_frs1) :
                                 (fp_less ? i_frs2 : i_frs1));
    wire [31:0] minmax_bits = (a_nan && b_nan) ? CANON_NAN :
                              a_nan ? i_frs2 : b_nan ? i_frs1 : minmax_normal;
    wire [4:0] minmax_flags = {(a_snan | b_snan), 4'b0000};

    wire [9:0] class_mask = a_inf && a_sign ? 10'b0000000001 :
                            (!a_nan && !a_inf && !a_zero && a_sign && (a_exp != 0)) ? 10'b0000000010 :
                            (!a_nan && !a_inf && !a_zero && a_sign && (a_exp == 0)) ? 10'b0000000100 :
                            (a_zero && a_sign) ? 10'b0000001000 :
                            (a_zero && !a_sign) ? 10'b0000010000 :
                            (!a_nan && !a_inf && !a_zero && !a_sign && (a_exp == 0)) ? 10'b0000100000 :
                            (!a_nan && !a_inf && !a_zero && !a_sign && (a_exp != 0)) ? 10'b0001000000 :
                            (a_inf && !a_sign) ? 10'b0010000000 :
                            a_snan ? 10'b0100000000 : 10'b1000000000;

    // Integer to single precision values.
    wire cvt_i_unsigned = (rs2f == 5'b00001);
    wire cvt_i_sign = !cvt_i_unsigned && i_xrs1[31];
    wire [31:0] cvt_i_mag32 = cvt_i_sign ? (~i_xrs1 + 32'd1) : i_xrs1;
    wire [63:0] cvt_i_mag64 = {32'b0, cvt_i_mag32};
    wire [6:0] cvt_i_lead;
    fpu_lead64 u_cvt_i_lead (.x(cvt_i_mag64), .y(cvt_i_lead));
    wire [6:0] cvt_i_left = (cvt_i_lead == 7'd64) ? 7'd0 : (7'd55 - cvt_i_lead);
    wire [63:0] cvt_i_sig;
    fpu_shl64 u_cvt_i_shift (.x(cvt_i_mag64), .sh(cvt_i_left), .y(cvt_i_sig));
    reg signed [11:0] cvt_i_lead_s;
    always @(*) begin
        cvt_i_lead_s[11:7] = 5'b0;
        cvt_i_lead_s[6:0] = cvt_i_lead;
    end
    wire signed [11:0] cvt_i_exp = 12'sd127 + cvt_i_lead_s;
    wire [36:0] cvt_i_pack;
    fpu_pack_round u_cvt_i_pack (.sign(cvt_i_sign), .exp_in(cvt_i_exp), .sig_in(cvt_i_sig), .rm(rm_eff), .y(cvt_i_pack));
    wire [31:0] cvt_i_bits = (cvt_i_mag32 == 32'b0) ? 32'b0 : cvt_i_pack[31:0];
    wire [4:0] cvt_i_flags = (cvt_i_mag32 == 32'b0) ? 5'b0 : cvt_i_pack[36:32];

    // Floating point to signed or unsigned integers.
    wire cvt_o_unsigned = (rs2f == 5'b00001);
    wire signed [11:0] cvt_f_e = a_exp_norm_s - 12'sd127;
    wire signed [11:0] cvt_rshift_s = 12'sd23 - cvt_f_e;
    wire [6:0] cvt_rshift = (cvt_rshift_s <= 12'sd0) ? 7'd0 :
                             (cvt_rshift_s > 12'sd64) ? 7'd64 : cvt_rshift_s[6:0];
    wire signed [11:0] cvt_lshift_s = cvt_f_e - 12'sd23;
    wire [6:0] cvt_lshift = (cvt_lshift_s <= 12'sd0) ? 7'd0 :
                             (cvt_lshift_s > 12'sd63) ? 7'd64 : cvt_lshift_s[6:0];
    wire [63:0] cvt_base = {40'b0, a_sig_norm};
    wire [63:0] cvt_trunc_l;
    wire [63:0] cvt_trunc_r;
    wire [63:0] cvt_trunc = (cvt_f_e >= 12'sd23) ? cvt_trunc_l : cvt_trunc_r;
    fpu_shl64 u_cvt_trunc_l (.x(cvt_base), .sh(cvt_lshift), .y(cvt_trunc_l));
    fpu_shr64 u_cvt_trunc_r (.x(cvt_base), .sh(cvt_rshift), .y(cvt_trunc_r));
    wire cvt_guard_raw;
    wire cvt_guard = (cvt_f_e < 12'sd23) ? cvt_guard_raw : 1'b0;
    fpu_guard64 u_cvt_guard (.x(cvt_base), .sh(cvt_rshift), .y(cvt_guard_raw));
    wire [6:0] cvt_below_guard = (cvt_rshift > 7'd0) ? (cvt_rshift - 7'd1) : 7'd0;
    wire cvt_sticky_raw;
    wire cvt_sticky = (cvt_f_e < 12'sd23) ? cvt_sticky_raw : 1'b0;
    fpu_low_nonzero64 u_cvt_sticky (.x(cvt_base), .sh(cvt_below_guard), .y(cvt_sticky_raw));
    wire cvt_inexact = cvt_guard | cvt_sticky;
    wire cvt_inc = (rm_eff == 3'b000) ? (cvt_guard & (cvt_sticky | cvt_trunc[0])) :
                   (rm_eff == 3'b001) ? 1'b0 :
                   (rm_eff == 3'b010) ? (a_sign & cvt_inexact) :
                   (rm_eff == 3'b011) ? ((~a_sign) & cvt_inexact) :
                   (rm_eff == 3'b100) ? cvt_guard : 1'b0;
    wire [63:0] cvt_mag_round = cvt_trunc + {{63{1'b0}}, cvt_inc};
    wire signed_over = (!a_sign && (cvt_mag_round > 64'h000000007FFFFFFF)) ||
                       (a_sign && (cvt_mag_round > 64'h0000000080000000));
    wire unsigned_over = (!a_sign && (cvt_mag_round > 64'h00000000FFFFFFFF)) ||
                         (a_sign && (cvt_mag_round != 64'b0));
    wire cvt_huge = (cvt_f_e > 12'sd31);
    wire cvt_range_bad = cvt_huge | (cvt_o_unsigned ? unsigned_over : signed_over);
    wire cvt_special_bad = a_nan | a_inf;
    wire cvt_nv = cvt_special_bad | cvt_range_bad;
    wire [31:0] cvt_signed_value = a_sign ? (~cvt_mag_round[31:0] + 32'd1) : cvt_mag_round[31:0];
    wire [31:0] cvt_bad_by_sign = cvt_o_unsigned ?
                                  (a_sign ? 32'h00000000 : 32'hFFFFFFFF) :
                                  (a_sign ? 32'h80000000 : 32'h7FFFFFFF);
    wire [31:0] cvt_bad_value = a_nan ? (cvt_o_unsigned ? 32'hFFFFFFFF : 32'h7FFFFFFF) : cvt_bad_by_sign;
    wire [31:0] cvt_f_int = cvt_nv ? cvt_bad_value : cvt_signed_value;
    wire [4:0] cvt_f_flags = {cvt_nv, 3'b000, (!cvt_nv && cvt_inexact)};

    // Read and update fflags, frm, and fcsr through CSR instructions.
    wire [31:0] csr_old = (csr_addr == 12'h001) ? {27'b0, fcsr[4:0]} :
                            (csr_addr == 12'h002) ? {29'b0, fcsr[7:5]} :
                                                   {24'b0, fcsr};
    wire csr_imm_form = funct3[2];
    wire [31:0] csr_src = csr_imm_form ? {27'b0, rs1f} : i_xrs1;
    wire [31:0] csr_new_full = ((funct3 == 3'b001) || (funct3 == 3'b101)) ? csr_src :
                               ((funct3 == 3'b010) || (funct3 == 3'b110)) ? (csr_old | csr_src) :
                                                                          (csr_old & ~csr_src);
    wire csr_setclear = (funct3 == 3'b010) || (funct3 == 3'b011) ||
                        (funct3 == 3'b110) || (funct3 == 3'b111);
    wire csr_write = is_csr && (!csr_setclear || (rs1f != 5'd0));
    wire [4:0] csr_next_fflags = !csr_write ? old_fflags :
                                  (csr_addr == 12'h001) ? csr_new_full[4:0] :
                                  (csr_addr == 12'h003) ? csr_new_full[4:0] : old_fflags;
    wire [2:0] csr_next_frm = !csr_write ? frm :
                              (csr_addr == 12'h002) ? csr_new_full[2:0] :
                              (csr_addr == 12'h003) ? csr_new_full[7:5] : frm;

    // Select the final floating-point result and exception flags.
    wire [31:0] fp_regular_result = is_add || is_sub ? add_bits :
                                    is_mul ? mul_bits :
                                    is_div ? div_bits :
                                    is_sqrt ? sqrt_bits :
                                    is_fused ? fma_bits :
                                    is_sign ? sign_bits :
                                    is_minmax ? minmax_bits :
                                    is_cvt_to_fp ? cvt_i_bits :
                                    is_fmv_w_x ? i_xrs1 : 32'b0;
    wire [4:0] fp_regular_flags = is_add || is_sub ? add_flags :
                                  is_mul ? mul_flags :
                                  is_div ? div_flags :
                                  is_sqrt ? sqrt_flags :
                                  is_fused ? fma_flags :
                                  is_minmax ? minmax_flags :
                                  is_cvt_to_fp ? cvt_i_flags : 5'b0;

    // Select integer results produced by FP comparisons, moves, conversions, and CSR reads.
    wire [31:0] int_regular_result = is_cmp ? cmp_int :
                                         is_fclass ? {22'b0, class_mask} :
                                         is_fmv_x_w ? i_frs1 :
                                         is_cvt_to_int ? cvt_f_int :
                                         is_csr ? csr_old : 32'b0;
    wire [4:0] int_regular_flags = is_cmp ? {cmp_nv, 4'b0000} :
                                        is_cvt_to_int ? cvt_f_flags : 5'b0;

    wire [4:0] inst_flags = fp_regular_flags | int_regular_flags;
    wire [4:0] flags_after_normal = old_fflags | inst_flags;
    wire [4:0] flags_after = is_csr ? csr_next_fflags : flags_after_normal;

    // Drive the FPU outputs and report the accrued flags after this instruction.
    assign o_fp_result = fp_regular_result;
    assign o_int_result = int_regular_result;
    assign o_fflags = o_rm_trap ? old_fflags : (i_valid ? flags_after : old_fflags);

    // Commit fcsr changes only when the instruction leaves the execute stage.
    always @(posedge i_clk) begin
        if (i_rst) begin
            fcsr <= 8'b0;
        end else if (i_valid && i_advance && !o_rm_trap) begin
            if (is_csr)
                fcsr <= {csr_next_frm, csr_next_fflags};
            else
                fcsr <= {frm, flags_after_normal};
        end
    end

endmodule

`default_nettype wire
