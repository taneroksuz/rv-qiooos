import wires::*;

module mul (
  input  logic        clock,
  input  mul_in_type  mul_in,
  output mul_out_type mul_out
);
  timeunit 1ns;
  timeprecision 1ps;

  logic signed [32:0] op1;
  logic signed [32:0] op2;

  logic signed [32:0] op1_q;
  logic signed [32:0] op2_q;
  logic        [ 0:0] low_q;

  logic signed [65:0] result;

  always_comb begin

    op1 = {(mul_in.mul_op.mulh | mul_in.mul_op.mulhsu) & mul_in.rdata1[31], mul_in.rdata1};
    op2 = {mul_in.mul_op.mulh & mul_in.rdata2[31], mul_in.rdata2};

  end

  always_ff @(posedge clock) begin
    op1_q <= op1;
    op2_q <= op2;
    low_q <= mul_in.mul_op.muls;
  end

  always_comb begin

    result         = op1_q * op2_q;
    mul_out.result = (low_q == 1) ? result[31:0] : result[63:32];

  end

endmodule
